package com.comsatel.cl2.reporting.cube;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.time.Instant;

@RestControllerAdvice
public class ApiErrorHandler {
    @ExceptionHandler(QueryEngineUnavailableException.class)
    @ResponseStatus(HttpStatus.SERVICE_UNAVAILABLE)
    public ApiError queryEngineUnavailable(QueryEngineUnavailableException exception) {
        return new ApiError(QueryEngineUnavailableException.CODE, exception.getMessage(), Instant.now());
    }

    @ExceptionHandler(StorageUnavailableException.class)
    @ResponseStatus(HttpStatus.SERVICE_UNAVAILABLE)
    public ApiError storageUnavailable(StorageUnavailableException exception) {
        return new ApiError(StorageUnavailableException.CODE, exception.getMessage(), Instant.now());
    }

    @ExceptionHandler(QueryTimeoutException.class)
    @ResponseStatus(HttpStatus.GATEWAY_TIMEOUT)
    public ApiError queryTimeout(QueryTimeoutException exception) {
        return new ApiError(QueryTimeoutException.CODE, exception.getMessage(), Instant.now());
    }

    @ExceptionHandler(IllegalArgumentException.class)
    @ResponseStatus(HttpStatus.BAD_REQUEST)
    public ApiError invalidSemanticQuery(IllegalArgumentException exception) {
        return new ApiError("INVALID_SEMANTIC_QUERY", exception.getMessage(), Instant.now());
    }

    public record ApiError(String code, String message, Instant timestamp) { }
}
