import Foundation

enum Node: Identifiable, Hashable //OBJECTIVE FS-2.1, FS-2.2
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
