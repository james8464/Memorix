# Login Process Flowchart

## Overview
This document provides a user-facing flowchart of the login authentication process in the Memorix app, showing the screens and actions visible to the user.

## Flowchart

### Mermaid Diagram

```mermaid
flowchart TD
    Start([App Launch]) --> CheckRememberMe{Remembered<br/>Login?}
    
    CheckRememberMe -->|Yes| Home[Home Screen]
    CheckRememberMe -->|No| WelcomeScreen[Welcome Screen]
    
    WelcomeScreen --> UserClicksSignIn[User clicks<br/>Sign In]
    UserClicksSignIn --> LoginScreen[Login Screen]
    
    LoginScreen --> UserEntersCredentials[User enters<br/>Username & Password]
    UserEntersCredentials --> UserClicksSignInButton[User clicks<br/>Sign In]
    
    UserClicksSignInButton --> Authenticate{Authenticate<br/>Credentials}
    
    Authenticate -->|Success| Home
    Authenticate -->|Failure| ShowError[Show Error Alert]
    
    ShowError --> LoginScreen
    
    LoginScreen --> ForgotPassword[User clicks<br/>Forgot Password]
    LoginScreen --> CreateAccount[User clicks<br/>Create Account]
    
    ForgotPassword --> ForgotPasswordScreen[Forgot Password Screen]
    CreateAccount --> CreateAccountScreen[Create Account Screen]
    
    style Start fill:#e1f5ff
    style Home fill:#d4edda
    style ShowError fill:#f8d7da
    style ForgotPasswordScreen fill:#fff3cd
    style CreateAccountScreen fill:#fff3cd
```

### ASCII Art Flowchart

```
                         ┌─────────────┐
                         │ App Launch  │
                         └──────┬──────┘
                                │
                                ▼
                    ┌───────────────────────┐
                    │ Remembered Login?     │
                    └───────┬───────────────┘
                            │
              ┌─────────────┴─────────────┐
              │                           │
             Yes                         No
              │                           │
              ▼                           ▼
    ┌─────────────────┐         ┌──────────────────┐
    │  Home Screen    │         │  Welcome Screen  │
    │   (Success)     │         └────────┬─────────┘
    └─────────────────┘                  │
                                        │
                                        ▼
                            ┌──────────────────────┐
                            │ User clicks Sign In  │
                            └──────────┬───────────┘
                                       │
                                       ▼
                            ┌──────────────────────┐
                            │   Login Screen        │
                            └──────────┬───────────┘
                                       │
                    ┌──────────────────┼──────────────────┐
                    │                  │                  │
                    ▼                  ▼                  ▼
        ┌──────────────────┐  ┌──────────────┐  ┌──────────────┐
        │ Enter Username   │  │ Forgot Pass? │  │ Create Acct? │
        │ & Password       │  └──────┬───────┘  └──────┬───────┘
        └────────┬─────────┘         │                  │
                 │                   ▼                  ▼
                 │          ┌──────────────────┐  ┌──────────────────┐
                 │          │ Forgot Password  │  │ Create Account  │
                 │          │     Screen       │  │     Screen      │
                 │          └──────────────────┘  └──────────────────┘
                 │
                 ▼
        ┌──────────────────┐
        │ User clicks      │
        │ Sign In button   │
        └────────┬─────────┘
                 │
                 ▼
        ┌──────────────────┐
        │ Authenticate     │
        │ Credentials      │
        └──────┬────────────┘
               │
    ┌──────────┴──────────┐
    │                     │
   Yes                   No
    │                     │
    ▼                     ▼
┌──────────┐      ┌──────────────┐
│  Home    │      │ Show Error   │
│  Screen  │      │    Alert     │
└──────────┘      └──────┬───────┘
                         │
                         ▼
                ┌────────────────┐
                │  Login Screen  │
                │   (Retry)      │
                └────────────────┘
```

## Process Stages

### 1. App Launch
- If user has "Remember Me" enabled, they are automatically logged in and taken to Home screen
- Otherwise, user sees Welcome screen

### 2. Welcome Screen
- User clicks "Sign in" button to proceed to Login screen

### 3. Login Screen
- User enters username and password
- User can toggle "Remember Me" checkbox
- User clicks "Sign in" button
- User can navigate to "Forgot Password" or "Create Account" screens

### 4. Authentication Result
- **Success**: User is taken to Home screen
- **Failure**: Error alert is shown, user remains on Login screen to retry

### 5. Alternative Paths
- **Forgot Password**: Navigates to password recovery screen
- **Create Account**: Navigates to account creation screen

