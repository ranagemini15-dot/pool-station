package config

import (
	"fmt"
	"net/url"
	"os"
	"strconv"
	"strings"
	"time"
)

type Config struct {
	AppEnv              string
	AppPort             string
	APIKey              string
	HRISHost            string
	HRISPort            string
	HRISDBName          string
	HRISUser            string
	HRISPassword        string
	HRISSSLMode         string
	HRISMaxOpenConns    int
	HRISMaxIdleConns    int
	HRISQueryTimeout    time.Duration
	IncludeGMAsDirector bool
	LeaveApprovedCodes  []string
	PermitApprovedCodes []string
}

func Load() (*Config, error) {
	cfg := &Config{
		AppEnv:              getEnv("APP_ENV", "development"),
		AppPort:             getEnv("APP_PORT", "8081"),
		APIKey:              strings.TrimSpace(os.Getenv("BRIDGE_API_KEY")),
		HRISHost:            strings.TrimSpace(os.Getenv("HRIS_DB_HOST")),
		HRISPort:            getEnv("HRIS_DB_PORT", "5432"),
		HRISDBName:          strings.TrimSpace(os.Getenv("HRIS_DB_NAME")),
		HRISUser:            strings.TrimSpace(os.Getenv("HRIS_DB_USER")),
		HRISPassword:        os.Getenv("HRIS_DB_PASSWORD"),
		HRISSSLMode:         getEnv("HRIS_DB_SSLMODE", "disable"),
		HRISMaxOpenConns:    getEnvInt("HRIS_DB_MAX_OPEN_CONNS", 5),
		HRISMaxIdleConns:    getEnvInt("HRIS_DB_MAX_IDLE_CONNS", 2),
		HRISQueryTimeout:    time.Duration(getEnvInt("HRIS_QUERY_TIMEOUT_SEC", 15)) * time.Second,
		IncludeGMAsDirector: getEnvBool("INCLUDE_GM_AS_DIRECTOR", true),
		LeaveApprovedCodes:  splitUpperCSV(os.Getenv("LEAVE_APPROVED_CODES")),
		PermitApprovedCodes: splitUpperCSV(os.Getenv("PERMIT_APPROVED_CODES")),
	}

	if cfg.HRISHost == "" || cfg.HRISDBName == "" || cfg.HRISUser == "" {
		return nil, fmt.Errorf("konfigurasi HRIS_DB_HOST, HRIS_DB_NAME, dan HRIS_DB_USER wajib diisi")
	}
	if cfg.AppEnv == "production" && cfg.APIKey == "" {
		return nil, fmt.Errorf("BRIDGE_API_KEY wajib diisi saat APP_ENV=production")
	}
	if cfg.HRISMaxOpenConns < 1 {
		cfg.HRISMaxOpenConns = 5
	}
	if cfg.HRISMaxIdleConns < 0 {
		cfg.HRISMaxIdleConns = 2
	}
	if cfg.HRISQueryTimeout <= 0 {
		cfg.HRISQueryTimeout = 15 * time.Second
	}
	return cfg, nil
}

func (c *Config) DSN() string {
	q := url.Values{}
	q.Set("sslmode", c.HRISSSLMode)
	q.Set("connect_timeout", "5")
	q.Set("options", "-c default_transaction_read_only=true")

	u := &url.URL{
		Scheme:   "postgres",
		User:     url.UserPassword(c.HRISUser, c.HRISPassword),
		Host:     fmt.Sprintf("%s:%s", c.HRISHost, c.HRISPort),
		Path:     "/" + c.HRISDBName,
		RawQuery: strings.ReplaceAll(q.Encode(), "+", "%20"),
	}
	return u.String()
}

func getEnv(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}

func getEnvInt(key string, fallback int) int {
	v := strings.TrimSpace(os.Getenv(key))
	if v == "" {
		return fallback
	}
	n, err := strconv.Atoi(v)
	if err != nil {
		return fallback
	}
	return n
}

func getEnvBool(key string, fallback bool) bool {
	v := strings.TrimSpace(strings.ToLower(os.Getenv(key)))
	if v == "" {
		return fallback
	}
	b, err := strconv.ParseBool(v)
	if err != nil {
		return fallback
	}
	return b
}

func splitUpperCSV(raw string) []string {
	parts := strings.Split(raw, ",")
	out := make([]string, 0, len(parts))
	for _, p := range parts {
		if t := strings.ToUpper(strings.TrimSpace(p)); t != "" {
			out = append(out, t)
		}
	}
	return out
}
