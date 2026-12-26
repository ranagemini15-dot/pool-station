package storage

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"log"
	"net/http"
	"net/url"
	"sort"
	"strconv"
	"strings"
	"time"
)

const (
	s3ServiceName  = "s3"
	s3AmzAlgorithm = "AWS4-HMAC-SHA256"
	s3TimeFormat   = "20060102T150405Z"
	s3DateFormat   = "20060102"
)

// S3Config configures an S3-compatible ObjectStorage client.
type S3Config struct {
	Provider      string
	Endpoint      string
	Bucket        string
	Region        string
	AccessKey     string
	SecretKey     string
	UsePathStyle  bool
	PublicBaseURL string
}

// S3Store implements ObjectStorage using pure Go stdlib AWS Signature V4.
type S3Store struct {
	provider      string
	endpointURL   *url.URL
	publicBaseURL *url.URL
	bucket        string
	region        string
	accessKey     string
	secretKey     string
	usePathStyle  bool
	client        *http.Client
}

// NewS3Store validates config and constructs a new S3Store.
func NewS3Store(cfg S3Config) (*S3Store, error) {
	rawEndpoint := strings.TrimRight(strings.TrimSpace(cfg.Endpoint), "/")
	if rawEndpoint == "" {
		return nil, errors.New("S3 endpoint wajib diisi")
	}
	if !strings.Contains(rawEndpoint, "://") {
		rawEndpoint = "http://" + rawEndpoint
	}
	if strings.Contains(strings.ToLower(rawEndpoint), "/browser") || strings.Contains(rawEndpoint, ":9001") {
		log.Printf("WARNING: S3 endpoint '%s' terlihat seperti Web Console MinIO (port 9001 / /browser). Endpoint S3 API MinIO biasanya berjalan di port :9000 tanpa path /browser.", rawEndpoint)
	}
	parsedEndpoint, err := url.Parse(rawEndpoint)
	if err != nil || parsedEndpoint.Host == "" {
		return nil, fmt.Errorf("S3 endpoint tidak valid: %s", rawEndpoint)
	}

	bucket := strings.Trim(strings.TrimSpace(cfg.Bucket), "/")
	if bucket == "" {
		return nil, errors.New("S3 bucket wajib diisi")
	}
	accessKey := strings.TrimSpace(cfg.AccessKey)
	secretKey := strings.TrimSpace(cfg.SecretKey)
	if accessKey == "" || secretKey == "" {
		return nil, errors.New("S3 access key dan secret key wajib diisi")
	}

	region := strings.TrimSpace(cfg.Region)
	if region == "" {
		region = "us-east-1"
	}
	provider := strings.ToUpper(strings.TrimSpace(cfg.Provider))
	if provider == "" {
		provider = "S3_CUSTOM"
	}

	var parsedPublic *url.URL
	if rawPub := strings.TrimRight(strings.TrimSpace(cfg.PublicBaseURL), "/"); rawPub != "" {
		if !strings.Contains(rawPub, "://") {
			rawPub = "https://" + rawPub
		}
		if u, uErr := url.Parse(rawPub); uErr == nil && u.Host != "" {
			parsedPublic = u
		}
	}

	return &S3Store{
		provider:      provider,
		endpointURL:   parsedEndpoint,
		publicBaseURL: parsedPublic,
		bucket:        bucket,
		region:        region,
		accessKey:     accessKey,
		secretKey:     secretKey,
		usePathStyle:  cfg.UsePathStyle,
		client: &http.Client{
			Timeout: 25 * time.Second,
		},
	}, nil
}

func (s *S3Store) Driver() string   { return "s3" }
func (s *S3Store) Provider() string { return s.provider }
func (s *S3Store) Bucket() string   { return s.bucket }
func (s *S3Store) Endpoint() string { return s.endpointURL.String() }

func (s *S3Store) targetURLAndHost(base *url.URL, key string) (fullURL string, hostHeader string, canonicalURI string) {
	basePath := strings.TrimRight(base.Path, "/")
	cleanKey := strings.TrimPrefix(strings.TrimSpace(key), "/")
	encodedKey := encodeS3Path(cleanKey)

	if s.usePathStyle {
		canonicalURI = basePath + "/" + encodeS3Segment(s.bucket)
		if cleanKey != "" {
			canonicalURI += "/" + encodedKey
		}
		hostHeader = base.Host
		fullURL = base.Scheme + "://" + hostHeader + canonicalURI
		return fullURL, hostHeader, canonicalURI
	}

	// Virtual-hosted style (e.g., AWS S3: https://bucket.s3.ap-southeast-1.amazonaws.com/key)
	hostHeader = s.bucket + "." + base.Host
	canonicalURI = basePath + "/"
	if cleanKey != "" {
		canonicalURI += encodedKey
	}
	fullURL = base.Scheme + "://" + hostHeader + canonicalURI
	return fullURL, hostHeader, canonicalURI
}

func (s *S3Store) signRequest(req *http.Request, hostHeader, canonicalURI string, payloadHash string, now time.Time) {
	amzDate := now.UTC().Format(s3TimeFormat)
	dateStamp := now.UTC().Format(s3DateFormat)

	req.Host = hostHeader
	req.Header.Set("x-amz-content-sha256", payloadHash)
	req.Header.Set("x-amz-date", amzDate)

	canonicalHeaders := fmt.Sprintf(
		"host:%s\nx-amz-content-sha256:%s\nx-amz-date:%s\n",
		hostHeader, payloadHash, amzDate,
	)
	signedHeaders := "host;x-amz-content-sha256;x-amz-date"

	canonicalQuery := canonicalQueryString(req.URL.Query())
	canonicalReq := strings.Join([]string{
		req.Method,
		canonicalURI,
		canonicalQuery,
		canonicalHeaders,
		signedHeaders,
		payloadHash,
	}, "\n")

	scope := fmt.Sprintf("%s/%s/%s/aws4_request", dateStamp, s.region, s3ServiceName)
	stringToSign := strings.Join([]string{
		s3AmzAlgorithm,
		amzDate,
		scope,
		sha256Hex([]byte(canonicalReq)),
	}, "\n")

	sigKey := deriveSigningKey(s.secretKey, dateStamp, s.region, s3ServiceName)
	signature := hex.EncodeToString(hmacSHA256(sigKey, stringToSign))

	authHeader := fmt.Sprintf(
		"%s Credential=%s/%s, SignedHeaders=%s, Signature=%s",
		s3AmzAlgorithm, s.accessKey, scope, signedHeaders, signature,
	)
	req.Header.Set("Authorization", authHeader)
}

func (s *S3Store) Put(ctx context.Context, key string, data []byte, contentType string) error {
	clean, ok := CleanObjectKey(key)
	if !ok {
		return errors.New("invalid object key")
	}
	fullURL, hostHeader, canonicalURI := s.targetURLAndHost(s.endpointURL, clean)
	req, err := http.NewRequestWithContext(ctx, http.MethodPut, fullURL, bytes.NewReader(data))
	if err != nil {
		return err
	}
	if strings.TrimSpace(contentType) == "" {
		contentType = "application/octet-stream"
	}
	req.Header.Set("Content-Type", contentType)
	req.ContentLength = int64(len(data))

	s.signRequest(req, hostHeader, canonicalURI, sha256Hex(data), time.Now().UTC())

	resp, err := s.client.Do(req)
	if err != nil {
		return fmt.Errorf("s3 put request failed: %w", err)
	}
	defer resp.Body.Close()

	switch resp.StatusCode {
	case http.StatusOK, http.StatusCreated, http.StatusNoContent:
		return nil
	default:
		msg, _ := io.ReadAll(io.LimitReader(resp.Body, 1024))
		return fmt.Errorf("s3 put returned HTTP %d: %s", resp.StatusCode, strings.TrimSpace(string(msg)))
	}
}

func (s *S3Store) Get(ctx context.Context, key string) (*Object, error) {
	clean, ok := CleanObjectKey(key)
	if !ok {
		return nil, errors.New("invalid object key")
	}
	fullURL, hostHeader, canonicalURI := s.targetURLAndHost(s.endpointURL, clean)
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, fullURL, nil)
	if err != nil {
		return nil, err
	}

	s.signRequest(req, hostHeader, canonicalURI, sha256Hex(nil), time.Now().UTC())

	resp, err := s.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("s3 get request failed: %w", err)
	}

	if resp.StatusCode == http.StatusNotFound {
		_ = resp.Body.Close()
		return nil, ErrNotFound
	}
	if resp.StatusCode != http.StatusOK {
		msg, _ := io.ReadAll(io.LimitReader(resp.Body, 1024))
		_ = resp.Body.Close()
		return nil, fmt.Errorf("s3 get returned HTTP %d: %s", resp.StatusCode, strings.TrimSpace(string(msg)))
	}

	ct := resp.Header.Get("Content-Type")
	if ct == "" {
		ct = "application/octet-stream"
	}
	return &Object{
		Body:          resp.Body,
		ContentType:   ct,
		ContentLength: resp.ContentLength,
		ETag:          resp.Header.Get("ETag"),
	}, nil
}

func (s *S3Store) Delete(ctx context.Context, key string) error {
	clean, ok := CleanObjectKey(key)
	if !ok {
		return errors.New("invalid object key")
	}
	fullURL, hostHeader, canonicalURI := s.targetURLAndHost(s.endpointURL, clean)
	req, err := http.NewRequestWithContext(ctx, http.MethodDelete, fullURL, nil)
	if err != nil {
		return err
	}

	s.signRequest(req, hostHeader, canonicalURI, sha256Hex(nil), time.Now().UTC())

	resp, err := s.client.Do(req)
	if err != nil {
		return fmt.Errorf("s3 delete request failed: %w", err)
	}
	defer resp.Body.Close()

	switch resp.StatusCode {
	case http.StatusOK, http.StatusNoContent, http.StatusNotFound:
		return nil
	default:
		msg, _ := io.ReadAll(io.LimitReader(resp.Body, 1024))
		return fmt.Errorf("s3 delete returned HTTP %d: %s", resp.StatusCode, strings.TrimSpace(string(msg)))
	}
}

func (s *S3Store) HealthCheck(ctx context.Context) error {
	fullURL, hostHeader, canonicalURI := s.targetURLAndHost(s.endpointURL, "")
	req, err := http.NewRequestWithContext(ctx, http.MethodHead, fullURL, nil)
	if err != nil {
		return err
	}

	s.signRequest(req, hostHeader, canonicalURI, sha256Hex(nil), time.Now().UTC())

	resp, err := s.client.Do(req)
	if err != nil {
		return fmt.Errorf("tidak dapat terhubung ke S3 endpoint %s: %w", s.endpointURL.String(), err)
	}
	defer resp.Body.Close()

	switch resp.StatusCode {
	case http.StatusOK, http.StatusNoContent:
		return nil
	case http.StatusNotFound:
		return fmt.Errorf("bucket '%s' tidak ditemukan di %s (HTTP 404)", s.bucket, s.endpointURL.String())
	case http.StatusForbidden:
		return fmt.Errorf("akses ke bucket '%s' ditolak — periksa Access Key & Secret Key (HTTP 403)", s.bucket)
	default:
		return fmt.Errorf("health check bucket '%s' mengembalikan HTTP %d", s.bucket, resp.StatusCode)
	}
}

func (s *S3Store) PresignGetURL(key string, expires time.Duration) (string, error) {
	clean, ok := CleanObjectKey(key)
	if !ok {
		return "", errors.New("invalid object key")
	}
	if expires < time.Minute {
		expires = time.Minute
	}
	if expires > 7*24*time.Hour {
		expires = 7 * 24 * time.Hour
	}

	base := s.endpointURL
	if s.publicBaseURL != nil {
		base = s.publicBaseURL
	}
	fullURL, hostHeader, canonicalURI := s.targetURLAndHost(base, clean)

	now := time.Now().UTC()
	amzDate := now.Format(s3TimeFormat)
	dateStamp := now.Format(s3DateFormat)
	scope := fmt.Sprintf("%s/%s/%s/aws4_request", dateStamp, s.region, s3ServiceName)

	q := url.Values{}
	q.Set("X-Amz-Algorithm", s3AmzAlgorithm)
	q.Set("X-Amz-Credential", s.accessKey+"/"+scope)
	q.Set("X-Amz-Date", amzDate)
	q.Set("X-Amz-Expires", strconv.FormatInt(int64(expires.Seconds()), 10))
	q.Set("X-Amz-SignedHeaders", "host")

	canonicalQuery := canonicalQueryString(q)
	canonicalHeaders := fmt.Sprintf("host:%s\n", hostHeader)
	canonicalReq := strings.Join([]string{
		http.MethodGet,
		canonicalURI,
		canonicalQuery,
		canonicalHeaders,
		"host",
		"UNSIGNED-PAYLOAD",
	}, "\n")

	stringToSign := strings.Join([]string{
		s3AmzAlgorithm,
		amzDate,
		scope,
		sha256Hex([]byte(canonicalReq)),
	}, "\n")

	sigKey := deriveSigningKey(s.secretKey, dateStamp, s.region, s3ServiceName)
	signature := hex.EncodeToString(hmacSHA256(sigKey, stringToSign))

	return fullURL + "?" + canonicalQuery + "&X-Amz-Signature=" + signature, nil
}

func sha256Hex(data []byte) string {
	sum := sha256.Sum256(data)
	return hex.EncodeToString(sum[:])
}

func hmacSHA256(key []byte, data string) []byte {
	mac := hmac.New(sha256.New, key)
	mac.Write([]byte(data))
	return mac.Sum(nil)
}

func deriveSigningKey(secretKey, dateStamp, region, service string) []byte {
	kDate := hmacSHA256([]byte("AWS4"+secretKey), dateStamp)
	kRegion := hmacSHA256(kDate, region)
	kService := hmacSHA256(kRegion, service)
	return hmacSHA256(kService, "aws4_request")
}

func encodeS3Segment(s string) string {
	var b strings.Builder
	for i := 0; i < len(s); i++ {
		c := s[i]
		if (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~' {
			b.WriteByte(c)
		} else {
			fmt.Fprintf(&b, "%%%02X", c)
		}
	}
	return b.String()
}

func encodeS3Path(p string) string {
	parts := strings.Split(p, "/")
	for i, part := range parts {
		parts[i] = encodeS3Segment(part)
	}
	return strings.Join(parts, "/")
}

func canonicalQueryString(values url.Values) string {
	if len(values) == 0 {
		return ""
	}
	keys := make([]string, 0, len(values))
	for k := range values {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	pairs := make([]string, 0, len(keys))
	for _, k := range keys {
		vals := append([]string(nil), values[k]...)
		sort.Strings(vals)
		ek := encodeS3Segment(k)
		for _, v := range vals {
			pairs = append(pairs, ek+"="+encodeS3Segment(v))
		}
	}
	return strings.Join(pairs, "&")
}
