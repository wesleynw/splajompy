package auth

import (
	"encoding/json"
	"errors"
	"net/http"

	"splajompy.com/api/v2/internal/utilities"
)

type Handler struct {
	svc *Service
}

func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

func (h *Handler) RegisterRESTRoutes(public, withAuth func(string, func(http.ResponseWriter, *http.Request))) {
	public("POST /register", h.Register)
	public("POST /login", h.Login)
	public("POST /otc/generate", h.GenerateOTC)
	public("POST /otc/verify", h.VerifyOTC)
	public("POST /send-email-verify", h.RequestEmailVerification)
	public("POST /email-verify", h.VerifyEmail)
	public("POST /username-availability", h.GetIsUsernameInUse)

	withAuth("POST /account/delete", h.DeleteAccount)
}

type LoginRequest struct {
	Identifier string `json:"identifier"`
	Password   string `json:"password"`
}

// Login authenticates a user with email/username and password.
// It validates credentials, creates a session, and returns an auth token.
//
// Request body should contain:
//   - identifier: email or username
//   - password: user's password
//
// Returns 200 with auth token on success, 400 for invalid credentials.
func (h *Handler) Login(w http.ResponseWriter, r *http.Request) {
	var request LoginRequest
	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Invalid request body")
		return
	}

	if request.Identifier == "" || request.Password == "" {
		utilities.HandleError(w, http.StatusBadRequest, "Validation error") // TODO: more comprehensive validation errors
		return
	}

	response, err := h.svc.LoginWithCredentials(r.Context(), (*Credentials)(&request))
	if err != nil {
		switch {
		case errors.Is(err, ErrUserNotFound):
			utilities.HandleError(w, http.StatusBadRequest, "This user doesn't exist")
		case errors.Is(err, ErrInvalidPassword):
			utilities.HandleError(w, http.StatusBadRequest, "Incorrect password")
		default:
			utilities.HandleError(w, http.StatusInternalServerError, "Something went wrong")
		}
		return
	}

	utilities.HandleSuccess(w, response)
}

type RegisterRequest struct {
	Email    string `json:"email"`
	Username string `json:"username"`
	Password string `json:"password"`
}

func (h *Handler) Register(w http.ResponseWriter, r *http.Request) {
	var request RegisterRequest
	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Invalid request body")
		return
	}

	response, err := h.svc.Register(r.Context(), request.Email, request.Username, request.Password)
	if err != nil {
		switch err {
		case ErrEmailTaken:
			utilities.HandleError(w, http.StatusBadRequest, "An account already exists with this email")
		case ErrUsernameTaken:
			utilities.HandleError(w, http.StatusBadRequest, "An account already exists with this username")
		case ErrUsernameInvalidFormat:
			utilities.HandleError(w, http.StatusBadRequest, "Username must start and end with a letter or number, and can only contain letters, numbers, periods, and underscores")
		case ErrUsernameTooShort:
			utilities.HandleError(w, http.StatusBadRequest, "Username must be at least 2 character")
		case ErrPasswordTooShort:
			utilities.HandleError(w, http.StatusBadRequest, "Password must be at least 8 characters")
		case ErrInvalidEmail:
			utilities.HandleError(w, http.StatusBadRequest, "Please enter a valid email address")
		default:
			utilities.HandleError(w, http.StatusBadRequest, err.Error())
		}
		return
	}

	utilities.HandleSuccess(w, response)
}

type GenerateOtcRequest struct {
	Identifier string `json:"identifier"`
}

func (h *Handler) GenerateOTC(w http.ResponseWriter, r *http.Request) {
	var request GenerateOtcRequest
	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Invalid request body")
		return
	}

	err := h.svc.ProcessOTC(r.Context(), request.Identifier)
	if err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Unable to generate code")
		return
	}

	utilities.HandleEmptySuccess(w)
}

type VerifyOtcRequest struct {
	Code       string `json:"code"`
	Identifier string `json:"identifier"`
}

func (h *Handler) VerifyOTC(w http.ResponseWriter, r *http.Request) {
	var request VerifyOtcRequest
	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Invalid request body")
		return
	}

	response, err := h.svc.VerifyOTCCode(r.Context(), request.Identifier, request.Code)
	if err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Unable to verify code")
		return
	}

	utilities.HandleSuccess(w, response)
}

type DeleteAccountRequest struct {
	Password string `json:"password"`
}

// DeleteAccount deletes the current users account, given the correct password.
//
// Request body should contain:
//   - password: user's password
//
// Returns 200 with auth token on success, 400 for invalid credentials.
func (h *Handler) DeleteAccount(w http.ResponseWriter, r *http.Request) {
	var request DeleteAccountRequest
	if err := json.NewDecoder(r.Body).Decode(&request); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Invalid request body")
		return
	}

	user := utilities.GetAuthenticatedUser(r)

	success, err := h.svc.VerifyPassword(r.Context(), user.Username, request.Password)
	if err != nil || !success {
		utilities.HandleError(w, http.StatusBadRequest, "Incorrect password")
		return
	}

	err = h.svc.DeleteAccount(r.Context(), *user)
	if err != nil {
		utilities.HandleError(w, http.StatusInternalServerError, "Something went wrong")
		return
	}

	utilities.HandleEmptySuccess(w)
}

type RequestEmailVerificationRequest struct {
	Email string `json:"email"`
}

func (h *Handler) RequestEmailVerification(w http.ResponseWriter, r *http.Request) {
	var body RequestEmailVerificationRequest
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, err.Error())
		return
	}

	_, err := h.svc.RequestEmailVerification(r.Context(), body.Email)
	if errors.Is(err, ErrEmailInUse) {
		utilities.HandleError(w, http.StatusConflict, "This email is already in use.")
		return
	} else if err != nil {
		utilities.HandleError(w, http.StatusInternalServerError, err.Error())
		return
	}

	utilities.HandleEmptySuccess(w)
}

type EmailVerificationRequest struct {
	Email string `json:"email"`
	Code  string `json:"code"`
}

func (h *Handler) VerifyEmail(w http.ResponseWriter, r *http.Request) {
	var body EmailVerificationRequest
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, err.Error())
		return
	}

	err := h.svc.VerifyEmail(r.Context(), body.Email, body.Code)
	if err != nil {
		utilities.HandleError(w, http.StatusBadRequest, "Unable to verify with this code!")
		return
	}

	utilities.HandleEmptySuccess(w)
}

type UsernameInUseRequest struct {
	Username string `json:"username"`
}

func (h *Handler) GetIsUsernameInUse(w http.ResponseWriter, r *http.Request) {
	var body UsernameInUseRequest
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		utilities.HandleError(w, http.StatusBadRequest, err.Error())
		return
	}

	inUse, err := h.svc.GetIsUsernameInUse(r.Context(), body.Username)
	if err != nil {
		utilities.HandleError(w, http.StatusInternalServerError, err.Error())
		return
	}
	if inUse {
		utilities.HandleError(w, http.StatusConflict, ErrUsernameTaken.Error())
		return
	}

	utilities.HandleEmptySuccess(w)
}
