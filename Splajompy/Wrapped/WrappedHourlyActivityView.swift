import SwiftUI

let hours = [
  "12AM", "1AM", "2AM", "3AM", "4AM", "5AM", "6AM", "7AM", "8AM", "9AM", "10AM",
  "11AM", "12PM", "1PM", "2PM", "3PM", "4PM", "5PM", "6PM", "7PM", "8PM", "9PM",
  "10PM", "11PM",
]

struct WrappedHourlyActivityView: View {
  var data: WrappedData
  var onContinue: () -> Void
  @State private var animatedHeights: [CGFloat] = Array(repeating: 0, count: 24)
  @State private var isShowingIntroText: Bool = true
  @State private var isShowingContinueButton: Bool = false

  var body: some View {
    VStack {
      if isShowingIntroText {
        Text("What does a day on Splajompy look like for you?")
          .fontDesign(.rounded)
          .font(.title2)
          .fontWeight(.bold)
          .multilineTextAlignment(.center)
          .padding()
          .task {
            try? await Task.sleep(for: Duration.seconds(2.5))
            isShowingIntroText = false
          }
      } else {
        GeometryReader { proxy in
          VStack {
            Text("Your day in Splajompy")
              .fontDesign(.rounded)
              .font(.title2)
              .fontWeight(.black)
              .padding(.bottom, 20)

            HStack {
              ForEach(Array(hours.enumerated()), id: \.offset) { index, elem in
                VStack {
                  ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 20)
                      .frame(height: proxy.size.height / 2.5)
                      .foregroundStyle(.thinMaterial)
                      .overlay {
                        RoundedRectangle(cornerRadius: 20)
                          .stroke(.gray.secondary)
                      }

                    RoundedRectangle(cornerRadius: 20)
                      .frame(
                        height: proxy.size.height / 2.5
                          * animatedHeights[index] / 100
                      )
                      .foregroundStyle(.green.gradient)
                      .shadow(
                        color: .green,
                        radius: 1
                      )
                      .compositingGroup()
                  }
                  Text(elem)
                    .font(.callout)
                    .fontDesign(.rounded)
                }
                .frame(maxWidth: .infinity)
              }
            }
            .padding()
            .onAppear {
              for index in 0..<24 {
                withAnimation(.bouncy.delay(Double(index) * 0.4)) {
                  animatedHeights[index] = CGFloat(
                    data.hourlyActivityData[index]
                  )
                }
              }

              DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                withAnimation {
                  isShowingContinueButton = true
                }
              }
            }
          }
          .frame(maxHeight: .infinity, alignment: .center)

        }
        .overlay(alignment: .bottom) {
          if isShowingContinueButton {
            Button("Continue") {
              onContinue()
            }
            .modify {
              if #available(iOS 26, macOS 26, *) {
                $0.buttonStyle(.glassProminent)
              } else {
                $0.buttonStyle(.borderedProminent)
              }
            }
            .buttonStyle(.borderedProminent)
            .fontWeight(.bold)
          }
        }
      }
    }
    .background(.blue.gradient.secondary)
    .animation(.default, value: isShowingIntroText)
  }
}

#Preview {
  WrappedHourlyActivityView(data: Mocks.wrappedData, onContinue: {})
}
