import SwiftUI

struct VictoryView: View {
    var onDone: () -> Void

    var body: some View {
        ZStack {
            Image("story_bg_victory")
                .resizable()
                .scaledToFit()
                .ignoresSafeArea()

            VStack {
                Spacer()

                Text("LEVEL COMPLETE")
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(.bottom, 12)

                Button("RETURN TO MENU") {
                    onDone()
                }
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundColor(.green)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.7))
                .cornerRadius(4)

                Spacer().frame(height: 40)
            }
        }
    }
}

