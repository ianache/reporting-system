package com.comsatel.cl2.reporting.cube;

public final class QueryEngineUnavailableException extends RuntimeException {
    public static final String CODE = "QUERY_ENGINE_UNAVAILABLE";

    public QueryEngineUnavailableException(String message, Throwable cause) {
        super(message, cause);
    }
}
