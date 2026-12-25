package pkg

import (
	"crypto/hmac"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"strconv"
	"strings"

	"golang.org/x/crypto/bcrypt"
)

// HashPassword hashes a plaintext password with bcrypt (cost = bcrypt.DefaultCost).
func HashPassword(plain string) (string, error) {
	hashed, err := bcrypt.GenerateFromPassword([]byte(plain), bcrypt.DefaultCost)
	if err != nil {
		return "", fmt.Errorf("bcrypt hash password: %w", err)
	}
	return string(hashed), nil
}

// VerifyPassword verifies a plaintext password against a stored bcrypt hash
// (with legacy PBKDF2-HMAC-SHA256 fallback so existing password hashes remain valid).
func VerifyPassword(storedHash, plain string) bool {
	trimmed := strings.TrimSpace(storedHash)
	if trimmed == "" {
		return false
	}
	if strings.HasPrefix(trimmed, "$2a$") || strings.HasPrefix(trimmed, "$2b$") || strings.HasPrefix(trimmed, "$2y$") {
		return bcrypt.CompareHashAndPassword([]byte(trimmed), []byte(plain)) == nil
	}
	return verifyLegacyPBKDF2(trimmed, plain)
}

func verifyLegacyPBKDF2(storedHash, plain string) bool {
	parts := strings.Split(storedHash, "$")
	if len(parts) != 4 || parts[0] != "pbkdf2_sha256" {
		return false
	}
	iter, err := strconv.Atoi(parts[1])
	if err != nil || iter < 1000 {
		return false
	}
	salt, err := hex.DecodeString(parts[2])
	if err != nil || len(salt) == 0 {
		return false
	}
	expected, err := hex.DecodeString(parts[3])
	if err != nil || len(expected) == 0 {
		return false
	}
	derived := pbkdf2SHA256([]byte(plain), salt, iter, len(expected))
	return subtle.ConstantTimeCompare(derived, expected) == 1
}

// pbkdf2SHA256 implements RFC 2898 PBKDF2 with HMAC-SHA256 using standard library primitives.
func pbkdf2SHA256(password, salt []byte, iter, keyLen int) []byte {
	const hashLen = sha256.Size
	numBlocks := (keyLen + hashLen - 1) / hashLen
	var buf [4]byte
	dk := make([]byte, 0, numBlocks*hashLen)
	u := make([]byte, hashLen)
	t := make([]byte, hashLen)

	for block := 1; block <= numBlocks; block++ {
		mac := hmac.New(sha256.New, password)
		mac.Write(salt)
		binary.BigEndian.PutUint32(buf[:], uint32(block))
		mac.Write(buf[:])
		dkBlock := mac.Sum(nil)
		copy(t, dkBlock)
		copy(u, dkBlock)

		for n := 2; n <= iter; n++ {
			mac.Reset()
			mac.Write(u)
			next := mac.Sum(u[:0])
			copy(u, next)
			for i := 0; i < hashLen; i++ {
				t[i] ^= u[i]
			}
		}
		dk = append(dk, t...)
	}
	return dk[:keyLen]
}
