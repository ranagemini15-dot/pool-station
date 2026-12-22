package pkg

import (
	"encoding/json"
	"errors"
	"log"
	"net/http"
)

// ApiMeta represents standard pagination metadata matching docs/openapi.yaml.
type ApiMeta struct {
	Page  int `json:"page"`
	Limit int `json:"limit"`
	Total int `json:"total"`
}

// ApiResponse represents the standard success JSON envelope matching docs/openapi.yaml.
type ApiResponse struct {
	Success bool   `json:"success"`
	Message string `json:"message"`
	Data    any    `json:"data,omitempty"`
	Meta    any    `json:"meta,omitempty"`
}

// ErrorDetail holds machine-readable code and human-readable message.
type ErrorDetail struct {
	Code    string `json:"code"`
	Message string `json:"message"`
}

// ApiError represents the standard error JSON envelope matching docs/openapi.yaml.
type ApiError struct {
	Success bool        `json:"success"`
	Error   ErrorDetail `json:"error"`
}

// AppError represents a domain or HTTP error with an explicit status code and error code.
type AppError struct {
	Status  int
	Code    string
	Message string
	Err     error
}

func (e *AppError) Error() string {
	if e.Err != nil {
		return e.Code + ": " + e.Message + " (" + e.Err.Error() + ")"
	}
	return e.Code + ": " + e.Message
}

func (e *AppError) Unwrap() error {
	return e.Err
}

// NewAppError creates a new AppError without an underlying cause.
func NewAppError(status int, code, message string) *AppError {
	return &AppError{
		Status:  status,
		Code:    code,
		Message: message,
	}
}

// WrapAppError creates a new AppError wrapping an underlying error.
func WrapAppError(status int, code, message string, err error) *AppError {
	return &AppError{
		Status:  status,
		Code:    code,
		Message: message,
		Err:     err,
	}
}

// WriteJSON serializes payload as JSON with the given HTTP status code.
func WriteJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(payload); err != nil {
		log.Printf("write json response error: %v", err)
	}
}

// RespondOK sends a standard success JSON response.
func RespondOK(w http.ResponseWriter, status int, message string, data any, meta any) {
	WriteJSON(w, status, ApiResponse{
		Success: true,
		Message: message,
		Data:    data,
		Meta:    meta,
	})
}

// RespondError sends a standard error JSON response.
func RespondError(w http.ResponseWriter, status int, code, message string) {
	WriteJSON(w, status, ApiError{
		Success: false,
		Error: ErrorDetail{
			Code:    code,
			Message: message,
		},
	})
}

// HandleError maps AppError to its HTTP response, otherwise logs and returns 500.
func HandleError(w http.ResponseWriter, err error) {
	var appErr *AppError
	if errors.As(err, &appErr) {
		RespondError(w, appErr.Status, appErr.Code, appErr.Message)
		return
	}
	log.Printf("unhandled internal error: %v", err)
	RespondError(w, http.StatusInternalServerError, "INTERNAL_SERVER_ERROR", "Terjadi kesalahan internal pada server")
}
