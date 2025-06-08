export enum AuthError {
  INVALID_SESSION = 'invalid_session',
  USER_NOT_FOUND = 'user_not_found',
  INVALID_CREDENTIALS = 'invalid_credentials',
  NETWORK_ERROR = 'network_error'
}

export const getAuthErrorMessage = (error: AuthError): string => {
  switch (error) {
    case AuthError.INVALID_SESSION:
      return 'Your session is invalid or the user ID format is incorrect. Please sign in again.';
    case AuthError.USER_NOT_FOUND:
      return 'User not found or data couldn\'t be processed. Please check your credentials.';
    case AuthError.INVALID_CREDENTIALS:
      return 'Invalid email or password.';
    case AuthError.NETWORK_ERROR:
      return 'Network error. Please check your connection and try again.';
    default:
      return 'An unknown error occurred.';
  }
}; 