package com.teamfinder.application;

class ApplicationConflictException extends RuntimeException {
    ApplicationConflictException(String message) {
        super(message);
    }
}
