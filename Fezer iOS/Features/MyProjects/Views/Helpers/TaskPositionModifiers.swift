import SwiftUI

// MARK: - Single Card Positioning
struct SingleCardPositionModifier: ViewModifier {
    let taskNumber: Int
    let positions: [Int: CGPoint]
    
    func body(content: Content) -> some View {
        content
            .offset(calculateSimpleOffset())
    }
    
    private func calculateSimpleOffset() -> CGSize {
        print("🎯 Simple positioning for task \(taskNumber)")
        
        // Tiny offsets to position cards RIGHT next to their dots
        let offset: CGSize
        switch taskNumber {
        case 1: // Bottom left dot - card just to the right
            offset = CGSize(width: 0, height: 0)
        case 2: // Bottom right dot - card just to the left
            offset = CGSize(width: 0, height: 0)
        case 3: // Top center dot - card just below
            offset = CGSize(width: 0, height: 0)
        default:
            offset = CGSize.zero
        }
        
        print("📍 Task \(taskNumber) offset: \(offset)")
        return offset
    }
}

// MARK: - Show All Cards Positioning  
struct ShowAllCardsPositionModifier: ViewModifier {
    let taskNumber: Int
    let positions: [Int: CGPoint]
    
    func body(content: Content) -> some View {
        content
            .offset(calculateSimpleShowAllOffset())
    }
    
    private func calculateSimpleShowAllOffset() -> CGSize {
        print("🎯 Simple show-all positioning for task \(taskNumber)")
        
        // Non-overlapping positions for show-all mode
        let offset: CGSize
        switch taskNumber {
        case 1: // Bottom left area - spread out more
            offset = CGSize(width: -10, height: -5)
        case 2: // Bottom right area - spread out more
            offset = CGSize(width: -10, height: -5)
        case 3: // Top center below - positioned to avoid others
            offset = CGSize(width: -10, height: -5)
        default:
            offset = CGSize.zero
        }
        
        print("📍 Show all task \(taskNumber) offset: \(offset)")
        return offset
    }
}

extension View {
    func positionedSingle(relative taskNumber: Int, in positions: [Int: CGPoint]) -> some View {
        self.modifier(SingleCardPositionModifier(taskNumber: taskNumber, positions: positions))
    }
    
    func positionedForShowAll(taskNumber: Int, in positions: [Int: CGPoint]) -> some View {
        self.modifier(ShowAllCardsPositionModifier(taskNumber: taskNumber, positions: positions))
    }
} 