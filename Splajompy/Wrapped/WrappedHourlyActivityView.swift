import SwiftUI

let hours = [
  "12AM", "1AM", "2AM", "3AM", "4AM", "5AM", "6AM", "7AM", "8AM", "9AM", "10AM",
  "11AM", "12PM", "1PM", "2PM", "3PM", "4PM", "5PM", "6PM", "7PM", "8PM", "9PM",
  "10PM", "11PM",
]

struct WrappedHourlyActivityView: View {
  var data: WrappedData
  var onContinue: () -> Void
  @State private var animatedWidths: [CGFloat] = Array(repeating: 0, count: 24)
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

            let rowHeight = max((proxy.size.height * 0.7) / CGFloat(hours.count), 8)

            VStack(spacing: 2) {
              ForEach(Array(hours.enumerated()), id: \.offset) { index, elem in
                HStack(spacing: 8) {
                  Text(elem)
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .frame(width: 40, alignment: .trailing)

                  GeometryReader { barProxy in
                    ZStack(alignment: .leading) {
                      Capsule()
                        .foregroundStyle(.thinMaterial)
                        .overlay {
                          Capsule()
                            .stroke(.gray.secondary)
                        }

                      Capsule()
                        .frame(width: barProxy.size.width * animatedWidths[index])
                        .foregroundStyle(.green.gradient)
                        .shadow(color: .green, radius: 1)
                        .compositingGroup()
                    }
                  }
                }
                .frame(height: rowHeight)
              }
            }
            .padding(.horizontal)
            .onAppear {
              let values = (0..<hours.count).map { index in
                index < data.hourlyActivityData.count
                  ? data.hourlyActivityData[index] : 0
              }
              let maxValue = CGFloat(max(values.max() ?? 0, 1))

              for index in 0..<hours.count {
                withAnimation(.bouncy.delay(Double(index) * 0.06)) {
                  animatedWidths[index] = CGFloat(values[index]) / maxValue
                }
              }

              DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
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
