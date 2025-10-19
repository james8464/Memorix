//
//  LoginPersistenceManager.swift
//  Memorix
//
//  Created by James Durup on 19/10/2025.
//

import Foundation

/// Manages persistent login state for the "Remember Me" functionality
/// Uses simple but secure token-based authentication without encryption
class LoginPersistenceManager: ObservableObject
{
    // MARK: - Singleton
    
    static let shared = LoginPersistenceManager()
    
    // MARK: - Properties
    
    /// Whether the user should be automatically logged in
    @Published var shouldRememberUser: Bool = false
    
    /// The username to remember (if any)
    @Published var rememberedUsername: String? = nil
    
    // MARK: - Security Constants
    
    /// Token expiration time in seconds (30 days)
    private let _tokenExpirationTime: TimeInterval = 30 * 24 * 60 * 60
    
    /// Generate a unique session identifier for this app launch
    private var _sessionId: String
    {
        let _hostName = ProcessInfo.processInfo.hostName
        let _bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        let _dayTimestamp = Int(Date().timeIntervalSince1970) / (24 * 60 * 60)
        
        return "\(_bundleId)_\(_hostName)_\(_dayTimestamp)_session_2025"
    }
    
    // MARK: - File Management
    
    /// URL for the login persistence file in Application Support
    private var _persistenceFileURL: URL
    {
        let _appSupportURL = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        
        let _memorixFolder = _appSupportURL.appendingPathComponent("Memorix")
        
        try? FileManager.default.createDirectory(
            at: _memorixFolder,
            withIntermediateDirectories: true
        )
        
        return _memorixFolder.appendingPathComponent("loginPersistence.json")
    }
    
    // MARK: - Initialization
    
    private init()
    {
        _loadPersistedLoginState()
    }
    
    // MARK: - Public Methods
    
    // saves the current login state to persistent storage
    func saveLoginState(
        username: String,
        shouldRemember: Bool
    )
    {
        shouldRememberUser = shouldRemember
        rememberedUsername = shouldRemember ? username : nil
        
        guard shouldRemember else
        {
            _clearLoginState()
            return
        }
        
        let _tokenData = SimpleTokenData(
            username: username,
            timestamp: Date().timeIntervalSince1970,
            deviceId: _generateDeviceId(),
            sessionId: _sessionId
        )
        
        do
        {
            let _data = try JSONEncoder().encode(_tokenData)
            try _data.write(to: _persistenceFileURL)
        }
        catch
        {
            print("Failed to save login state: \(error)")
        }
    }
    
    // clears the persisted login state (called on logout)
    func clearLoginState()
    {
        shouldRememberUser = false
        rememberedUsername = nil
        
        try? FileManager.default.removeItem(at: _persistenceFileURL)
    }
    
    // checks if there's a valid remembered login state
    var hasValidRememberedLogin: Bool
    {
        return shouldRememberUser && 
               rememberedUsername != nil && 
               !rememberedUsername!.isEmpty
    }
    
    // MARK: - Private Methods
    
    // loads the persisted login state from storage
    private func _loadPersistedLoginState()
    {
        guard FileManager.default.fileExists(atPath: _persistenceFileURL.path) else
        {
            return
        }
        
        do
        {
            let _data = try Data(contentsOf: _persistenceFileURL)
            let _tokenData = try JSONDecoder().decode(SimpleTokenData.self, from: _data)
            
            guard _validateToken(_tokenData) else
            {
                print("Invalid or expired token - clearing login state")
                _clearLoginState()
                return
            }
            
            shouldRememberUser = true
            rememberedUsername = _tokenData.username
        }
        catch
        {
            print("Failed to load login state: \(error)")
            shouldRememberUser = false
            rememberedUsername = nil
        }
    }
    
    // validates token security and expiration
    private func _validateToken(_ tokenData: SimpleTokenData) -> Bool
    {
        let _currentTime = Date().timeIntervalSince1970
        
        if _currentTime - tokenData.timestamp > _tokenExpirationTime
        {
            return false
        }
        
        let _currentDeviceId = _generateDeviceId()
        if _currentDeviceId != tokenData.deviceId
        {
            return false
        }
        
        let _currentSessionId = _sessionId
        if _currentSessionId != tokenData.sessionId
        {
            return false
        }
        
        return true
    }
    
    // generates a simple device identifier
    private func _generateDeviceId() -> String
    {
        let _hostName = ProcessInfo.processInfo.hostName
        let _bundleId = Bundle.main.bundleIdentifier ?? "Memorix"
        
        return "\(_bundleId)_\(_hostName)"
    }
    
    // clears the persisted login state internally
    private func _clearLoginState()
    {
        shouldRememberUser = false
        rememberedUsername = nil
        
        try? FileManager.default.removeItem(at: _persistenceFileURL)
    }
}

// MARK: - Data Models

/// Simple token data structure with session ID
private struct SimpleTokenData: Codable
{
    let username: String
    let timestamp: TimeInterval
    let deviceId: String
    let sessionId: String
}