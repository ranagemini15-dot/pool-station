package config

import (
	"errors"
	"log"
	"os"
	"strings"

	"github.com/joho/godotenv"
)

// Config holds application configuration loaded from environment variables.
type Config struct {
	AppEnv             string
	AppPort            string
	DBURL              string
	JWTSecret          string
	HRISWebhookSecret  string
	IntegrationEncKey  string
	ReportImageDir     string
	CORSAllowedOrigins []string
}

// Load reads .env (if present) and parses required environment variables.
func Load() (*Config, error) {
	if err := godotenv.Load(); err != nil && !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}

	cfg := &Config{
		AppEnv:            getEnv("APP_ENV", "development"),
		AppPort:           getEnv("APP_PORT", "8080"),
		DBURL:             strings.TrimSpace(os.Getenv("DB_URL")),
		JWTSecret:         strings.TrimSpace(os.Getenv("JWT_SECRET")),
		HRISWebhookSecret: strings.TrimSpace(os.Getenv("HRIS_WEBHOOK_SECRET")),
		IntegrationEncKey: strings.TrimSpace(os.Getenv("INTEGRATION_ENC_KEY")),
		ReportImageDir:    getEnv("REPORT_IMAGE_DIR", "pool/report/image"),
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
