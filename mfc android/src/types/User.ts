export interface User {
  id: string;
  email: string;
  firstName?: string;
  lastName?: string;
  role: UserRole;
}

export enum UserRole {
  ADMIN = 'admin',
  CLIENT = 'client',
  EMPLOYEE = 'employee'
}

export interface UserResponseWithNames {
  id: string;
  email: string;
  first_name?: string;
  last_name?: string;
  role: string;
}

// Computed properties as functions
export const getUserDisplayName = (user: User): string => {
  if (user.firstName && user.lastName) {
    return `${user.firstName} ${user.lastName}`;
  } else if (user.firstName) {
    return user.firstName;
  } else if (user.lastName) {
    return user.lastName;
  }
  return user.email;
}; 