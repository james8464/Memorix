import Foundation

struct UsernameValidationResult: Equatable
{
    let isValid: Bool
    let errorMessage: String?
    
    // sets up instance
    init(username: String)
    {
        if username.isEmpty
        {
            self.isValid = false
            self.errorMessage = nil
        }
        else if username.count < 3
        {
            self.isValid = false
            self.errorMessage = "Username must be at least 3 characters long"
        }
        else if username.contains(" ") || username.contains("\t") || username.contains("\n")
        {
            self.isValid = false
            self.errorMessage = "Username cannot contain spaces"
        }
        else if DatabaseOperations.getUserByUsername(username) != nil
        {
            self.isValid = false
            self.errorMessage = "Username is already taken"
        }
        else
        {
            self.isValid = true
            self.errorMessage = nil
        }
    }
}
