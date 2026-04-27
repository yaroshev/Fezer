import Foundation

/// Convenience façade bundling the read-only (IN) and write (OUT) ports that power the
/// Project Details feature.  Use these static references everywhere instead of directly
/// referencing the concrete Supabase implementations. This keeps the architecture
/// flexible (e.g. we can swap to a local stub in tests).
@MainActor
enum ProjectDetailsPort {
    /// Read-only queries (fetch blueprints, phases, pins, etc.)
    static let IN: ProjectDetailsPortIN = SupabaseProjectDetailsPortIN.shared

    /// Mutations (create / update / delete operations)
    static let OUT: ProjectDetailsPortOUT = SupabaseProjectDetailsPortOUT.shared
} 