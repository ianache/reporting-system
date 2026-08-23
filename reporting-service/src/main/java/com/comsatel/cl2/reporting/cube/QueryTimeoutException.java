package com.comsatel.cl2.reporting.cube;

public final class QueryTimeoutException extends RuntimeException {
    public static final String CODE = "QUERY_TIMEOUT";
    public QueryTimeoutException(String message, Throwable cause) { super(message, cause); }
}
