package storage

import (
	"context"
	"errors"
	"fmt"
	"mime"
	"os"
	"path/filepath"
	"strings"
	"time"
)

// LocalStore stores binary objects safely on the local filesystem.
type LocalStore struct {
	baseDir string
}

// NewLocalStore creates a LocalStore rooted at baseDir.
func NewLocalStore(baseDir string) (*LocalStore, error) {
	dir := strings.TrimSpace(baseDir)
	if dir == "" {
		dir = "pool/report/image"
	}
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return nil, fmt.Errorf("create local storage dir: %w", err)
	}
	abs, err := filepath.Abs(dir)
	if err != nil {
		return nil, fmt.Errorf("resolve local storage dir: %w", err)
	}
	return &LocalStore{baseDir: abs}, nil
}

func (l *LocalStore) Driver() string   { return "local" }
func (l *LocalStore) Provider() string { return "LOCAL" }
func (l *LocalStore) Bucket() string   { return "" }
func (l *LocalStore) Endpoint() string { return l.baseDir }

func (l *LocalStore) resolvePath(key string) (string, error) {
	clean, ok := CleanObjectKey(key)
	if !ok {
		return "", errors.New("invalid object key")
	}
	fullPath, err := filepath.Abs(filepath.Join(l.baseDir, filepath.FromSlash(clean)))
	if err != nil {
		return "", errors.New("invalid object path")
	}
	baseWithSep := strings.ToLower(l.baseDir + string(os.PathSeparator))
	if !strings.HasPrefix(strings.ToLower(fullPath), baseWithSep) {
		return "", errors.New("object path escapes base directory")
	}
	return fullPath, nil
}

func (l *LocalStore) Put(_ context.Context, key string, data []byte, _ string) error {
	fullPath, err := l.resolvePath(key)
	if err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Dir(fullPath), 0o755); err != nil {
		return fmt.Errorf("create parent dir: %w", err)
	}
	if err := os.WriteFile(fullPath, data, 0o644); err != nil {
		return fmt.Errorf("write local object: %w", err)
	}
	return nil
}

func (l *LocalStore) Get(_ context.Context, key string) (*Object, error) {
	fullPath, err := l.resolvePath(key)
	if err != nil {
		return nil, err
	}
	f, err := os.Open(fullPath)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return nil, ErrNotFound
		}
		return nil, fmt.Errorf("open local object: %w", err)
	}
	info, err := f.Stat()
	if err != nil {
		_ = f.Close()
		return nil, fmt.Errorf("stat local object: %w", err)
	}
	ct := mime.TypeByExtension(strings.ToLower(filepath.Ext(fullPath)))
	if ct == "" {
		ct = "application/octet-stream"
	}
	return &Object{
		Body:          f,
		ContentType:   ct,
		ContentLength: info.Size(),
	}, nil
}

func (l *LocalStore) Delete(_ context.Context, key string) error {
	fullPath, err := l.resolvePath(key)
	if err != nil {
		return err
	}
	if err := os.Remove(fullPath); err != nil && !errors.Is(err, os.ErrNotExist) {
		return fmt.Errorf("remove local object: %w", err)
	}
	return nil
}

func (l *LocalStore) HealthCheck(_ context.Context) error {
	info, err := os.Stat(l.baseDir)
	if err != nil {
		return err
	}
	if !info.IsDir() {
		return errors.New("local storage base path is not a directory")
	}
	return nil
}

func (l *LocalStore) PresignGetURL(_ string, _ time.Duration) (string, error) {
	return "", nil
}
