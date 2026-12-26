package config

import (
	"errors"
	"log"
	"os"
	"strconv"
	"strings"

	"github.com/joho/godotenv"
)

// Config holds application configuration loaded from environment variables.
type Config struct {
	AppEnv              string
	AppPort             string
	DBURL               string
	DBMaxConns          int32
	DBMinConns          int32
	JWTSecret           string
	HRISWebhookSecret   string
	IntegrationEncKey   string
	ReportImageDir      string
	StorageDriver       string
	StorageProvider     string
	S3Endpoint          string
	S3Bucket            string
	S3Region            string
	S3AccessKey         string
	S3SecretKey         string
	S3UsePathStyle      bool
	S3PublicBaseURL     string
	S3PresignTTLMinutes int
	CORSAllowedOrigins  []string
}

// Load reads .env (if present) and parses required environment variables.
func Load() (*Config, error) {
	if err := godotenv.Load(); err != nil && !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}

	s3Endpoint := strings.TrimSpace(os.Getenv("S3_ENDPOINT"))
	s3Bucket := getEnv("S3_BUCKET", "pool-station-media")
	s3AccessKey := strings.TrimSpace(os.Getenv("S3_ACCESS_KEY"))
	s3SecretKey := strings.TrimSpace(os.Getenv("S3_SECRET_KEY"))
	storageDriver := strings.ToLower(strings.TrimSpace(os.Getenv("STORAGE_DRIVER")))
	if storageDriver == "" {
		if s3Endpoint != "" && s3Bucket != "" && s3AccessKey != "" && s3SecretKey != "" {
			storageDriver = "s3"
		} else {
			storageDriver = "local"
		}
	}

	usePathStyle := true
	if raw := strings.TrimSpace(os.Getenv("S3_USE_PATH_STYLE")); raw != "" {
		if b, err := strconv.ParseBool(raw); err == nil {
			usePathStyle = b
		}
	}

	presignTTL := 15
	if raw := strings.TrimSpace(os.Getenv("S3_PRESIGN_TTL_MINUTES")); raw != "" {
		if n, err := strconv.Atoi(raw); err == nil && n >= 1 && n <= 10080 {
			presignTTL = n
		}
	}

	dbMaxConns := int32(25)
	if raw := strings.TrimSpace(os.Getenv("DB_MAX_CONNS")); raw != "" {
		if n, err := strconv.Atoi(raw); err == nil && n >= 2 && n <= 200 {
			dbMaxConns = int32(n)
		}
	}
	dbMinConns := int32(2)
	if raw := strings.TrimSpace(os.Getenv("DB_MIN_CONNS")); raw != "" {
		if n, err := strconv.Atoi(raw); err == nil && n >= 0 && n <= int(dbMaxConns) {
			dbMinConns = int32(n)
		}
	}

	cfg := &Config{
		AppEnv:              getEnv("APP_ENV", "development"),
		AppPort:             getEnv("APP_PORT", "8080"),
		DBURL:               strings.TrimSpace(os.Getenv("DB_URL")),
		DBMaxConns:          dbMaxConns,
		DBMinConns:          dbMinConns,
		JWTSecret:           strings.TrimSpace(os.Getenv("JWT_SECRET")),
		HRISWebhookSecret:   strings.TrimSpace(os.Getenv("HRIS_WEBHOOK_SECRET")),
		IntegrationEncKey:   strings.TrimSpace(os.Getenv("INTEGRATION_ENC_KEY")),
		ReportImageDir:      getEnv("REPORT_IMAGE_DIR", "pool/report/image"),
		StorageDriver:       storageDriver,
		StorageProvider:     strings.ToUpper(getEnv("STORAGE_PROVIDER", "MINIO")),
		S3Endpoint:          s3Endpoint,
		S3Bucket:            s3Bucket,
		S3Region:            getEnv("S3_REGION", "us-east-1"),
		S3AccessKey:         s3AccessKey,
		S3SecretKey:         s3SecretKey,
		S3UsePathStyle:      usePathStyle,
		S3PublicBaseURL:     strings.TrimSpace(os.Getenv("S3_PUBLIC_BASE_URL")),
		S3PresignTTLMinutes: presignTTL,
	}
	if rawOrigins := strings.TrimSpace(os.Getenv("CORS_ALLOWED_ORIGINS")); rawOrigins != "" {
		for _, part := range strings.Split(rawOrigins, ",") {
			if origin := strings.TrimSpace(part); origin != "" {
				cfg.CORSAllowedOrigins = append(cfg.CORSAllowedOrigins, origin)
			}
		}
	}

	if cfg.DBURL == "" {
		return nil, errors.New("DB_URL environment variable is required")
	}

	if cfg.IntegrationEncKey == "" {
		if cfg.AppEnv == "development" {
			if cfg.JWTSecret != "" {
				cfg.IntegrationEncKey = "dev-derived:" + cfg.JWTSecret
			} else {
				cfg.IntegrationEncKey = "pool-station-dev-integration-key-change-me"
			}
			log.Printf("WARNING: INTEGRATION_ENC_KEY belum diset; menggunakan kunci fallback mode development")
		} else {
			return nil, errors.New("INTEGRATION_ENC_KEY environment variable is required in non-development mode")
		}
	}

	if cfg.JWTSecret == "" {
		if cfg.AppEnv == "development" {
			cfg.JWTSecret = "pool-station-dev-jwt-secret-change-me"
			log.Printf("WARNING: JWT_SECRET belum diset; menggunakan secret fallback mode development")
		} else {
			return nil, errors.New("JWT_SECRET environment variable is required in non-development mode")
		}
	}

	return cfg, nil
}

func getEnv(key, fallback string) string {
	val := strings.TrimSpace(os.Getenv(key))
	if val == "" {
		return fallback
	}
	return val
}
