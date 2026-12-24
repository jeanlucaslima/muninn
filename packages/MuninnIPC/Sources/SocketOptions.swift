import Darwin

/// Options for the client's socket. (The server ignores SIGPIPE process-wide;
/// the CLI can't, or `muninn list | head` would stop ending quietly.)
enum SocketOptions {
    /// Writing to a peer that has gone returns EPIPE instead of raising
    /// SIGPIPE, whose default action kills the process.
    static func disableSIGPIPE(_ fd: Int32) {
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    /// Bounds each blocking read and write.
    static func setTimeout(_ fd: Int32, _ timeout: Duration) {
        let (seconds, attoseconds) = timeout.components
        var value = timeval(tv_sec: Int(seconds), tv_usec: Int32(attoseconds / 1_000_000_000_000))
        let size = socklen_t(MemoryLayout<timeval>.size)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &value, size)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &value, size)
    }
}
