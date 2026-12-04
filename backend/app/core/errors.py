"""One error envelope for the API and an HTML page for the admin."""

from __future__ import annotations

from typing import Any

from flask import jsonify, render_template, request
from werkzeug.exceptions import HTTPException

DEFAULT_CODES = {
    400: "bad_request",
    401: "unauthorized",
    403: "forbidden",
    404: "not_found",
    405: "method_not_allowed",
    409: "conflict",
    422: "validation_error",
    429: "rate_limited",
    500: "internal_error",
    503: "service_unavailable",
}


class ApiError(Exception):
    """Raised by services; rendered by the global handler."""

    def __init__(
        self,
        code: str,
        message: str,
        status: int = 400,
        details: Any = None,
        headers: dict | None = None,
    ) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.status = status
        self.details = details or {}
        self.headers = headers or {}

    def to_response(self):
        response = jsonify(
            {"error": {"code": self.code, "message": self.message, "details": self.details}}
        )
        response.status_code = self.status
        for key, value in self.headers.items():
            response.headers[key] = value
        return response


def not_found(entity: str = "Resource") -> ApiError:
    return ApiError("not_found", f"{entity} not found", 404)


def conflict(message: str, details: Any = None) -> ApiError:
    return ApiError("conflict", message, 409, details)


def validation(message: str, details: Any = None) -> ApiError:
    return ApiError("validation_error", message, 422, details)


def forbidden(message: str = "You do not have access to this resource") -> ApiError:
    return ApiError("forbidden", message, 403)


def is_api_request() -> bool:
    return request.path.startswith("/api/") or request.path.startswith("/api")


def register_error_handlers(app) -> None:
    @app.errorhandler(ApiError)
    def _handle_api_error(exc: ApiError):
        return exc.to_response()

    @app.errorhandler(HTTPException)
    def _handle_http(exc: HTTPException):
        status = exc.code or 500
        code = DEFAULT_CODES.get(status, "http_error")
        if is_api_request():
            return (
                jsonify(
                    {"error": {"code": code, "message": exc.description or code, "details": {}}}
                ),
                status,
            )
        return (
            render_template("admin/error.html", status=status, message=exc.description or code),
            status,
        )

    @app.errorhandler(Exception)
    def _handle_unexpected(exc: Exception):
        app.logger.exception("unhandled error: %s", exc)
        if is_api_request():
            return (
                jsonify(
                    {
                        "error": {
                            "code": "internal_error",
                            "message": "Unexpected error. Check the server log.",
                            "details": {},
                        }
                    }
                ),
                500,
            )
        return render_template("admin/error.html", status=500, message="Unexpected error"), 500
