import SwiftUI

struct StoryView: View {
    var onContinue: () -> Void

    var body: some View {
        ZStack {
            Image("story_bg_earth")
                .resizable()
                .scaledToFit()
                .ignoresSafeArea()

            VStack {
                Spacer()

                Text("PHOBOS BASE\nMARS ORBIT")
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 24)

                Button("PRESS TO ENTER THE BASE") {
                    onContinue()
                }
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundColor(.red)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.7))
                .cornerRadius(4)

                Spacer().frame(height: 40)
            }
        }
    }
}

