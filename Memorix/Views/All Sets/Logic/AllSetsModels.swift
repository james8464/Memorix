import Foundation

enum Node: Identifiable, Hashable
{
    case folder(Folder)
    case set(FlashcardSet)

    var id: UUID
    {
        switch self
        {
        case .folder(let _f):
            return _f.id
        case .set(let _s):
            return _s.id
        }
    }

    var name: String
    {
        switch self
        {
        case .folder(let _f):
            return _f.name
        case .set(let _s):
            return _s.name
        }
    }

    var children: [Node]
    {
        switch self
        {
        case .folder(let _f):
            return _f.children
        case .set:
            return []
        }
    }

    var isFolder: Bool
    {
        if case .folder = self
        {
            return true
        }
        else
        {
            return false
        }
    }
}


struct Folder: Identifiable, Hashable
{
    let id: UUID
    var name: String
    var children: [Node]

    // sets up instance
    init(id: UUID = UUID(), name: String, children: [Node] = [])
    {
        self.id = id
        self.name = name
        self.children = children
    }
}


struct FlashcardSet: Identifiable, Hashable
{
    let id: UUID
    var name: String

    // sets up instance
    init(id: UUID = UUID(), name: String)
    {
        self.id = id
        self.name = name
    }
}
