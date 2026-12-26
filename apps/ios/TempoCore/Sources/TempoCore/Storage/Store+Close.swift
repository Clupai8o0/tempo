import GRDB

extension Store {
    /// Lets go of the file, so it can be deleted or opened again. Every later call on this store throws.
    public func close() throws {
        try database.writer.close()
    }
}
