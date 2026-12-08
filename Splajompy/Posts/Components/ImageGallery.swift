import NukeUI
import SwiftUI

enum ImageLayoutPreference: String {
  case grid
  case carousel
}

struct ImageGallery: View {
  let images: [ImageModel]

  @State private var selectedImage: ImageItem? = nil
  @Namespace var animation
  @AppStorage("image_layout_preference") private var imageLayoutPreference:
    ImageLayoutPreference =
      .carousel

  var body: some View {
    Group {
      if images.isEmpty {
        EmptyView()
      } else if images.count == 1, let firstImage = images.first {
        SingleImageCellView(
          animation: animation,
          image: firstImage,
          onSelect: { url in selectedImage = ImageItem(id: 0, url: url) }
        )
      } else {
        #if os(iOS)
          if imageLayoutPreference == .carousel {
            ImageCarousel(images: images)
              .ignoresSafeArea(.container, edges: .horizontal)
          } else {
            multipleImagesLayout()
          }
        #else
          multipleImagesLayout()
        #endif
      }
    }
    #if os(iOS)
      .fullScreenCover(item: $selectedImage) { imageItem in
        ImagePager(
          imageUrls: images.map { $0.imageBlobUrl },
          initialIndex: imageItem.id,
          onDismiss: { selectedImage = nil },
          namespace: animation
        )
      }
    #else
      .sheet(item: $selectedImage) { imageItem in
        ImagePager(
          imageUrls: images.map { $0.url },
          initialIndex: imageItem.id,
          onDismiss: { selectedImage = nil },
          namespace: animation
        )
        .presentationSizing(.page)
      }
    #endif
  }

  private func multipleImagesLayout() -> some View {
    GeometryReader { geometry in
      if images.count == 2 {
        HStack(spacing: 4) {
          imageCell(
            index: 0,
            width: (geometry.size.width - 4) / 2,
            height: geometry.size.height,
            bottomTrailing: 0,
            topTrailing: 0
          )

          imageCell(
            index: 1,
            width: (geometry.size.width - 4) / 2,
            height: geometry.size.height,
            topLeading: 0,
            bottomLeading: 0
          )
        }
      } else if images.count == 3 {
        HStack(spacing: 4) {
          imageCell(
            index: 0,
            width: (geometry.size.width - 4) / 2,
            height: geometry.size.height,
            bottomTrailing: 0,
            topTrailing: 0
          )

          VStack(spacing: 4) {
            imageCell(
              index: 1,
              width: (geometry.size.width - 4) / 2,
              height: (geometry.size.height - 4) / 2,
              topLeading: 0,
              bottomLeading: 0,
              bottomTrailing: 0
            )

            imageCell(
              index: 2,
              width: (geometry.size.width - 4) / 2,
              height: (geometry.size.height - 4) / 2,
              topLeading: 0,
              bottomLeading: 0,
              topTrailing: 0
            )
          }
        }
      } else {
        VStack(spacing: 4) {
          HStack(spacing: 4) {
            imageCell(
              index: 0,
              width: (geometry.size.width - 4) / 2,
              height: (geometry.size.height - 4) / 2,
              bottomLeading: 0,
              bottomTrailing: 0,
              topTrailing: 0
            )
            imageCell(
              index: 1,
              width: (geometry.size.width - 4) / 2,
              height: (geometry.size.height - 4) / 2,
              topLeading: 0,
              bottomLeading: 0,
              bottomTrailing: 0
            )
          }
          HStack(spacing: 4) {
            imageCell(
              index: 2,
              width: (geometry.size.width - 4) / 2,
              height: (geometry.size.height - 4) / 2,
              topLeading: 0,
              bottomTrailing: 0,
              topTrailing: 0
            )
            ZStack {
              imageCell(
                index: 3,
                width: (geometry.size.width - 4) / 2,
                height: (geometry.size.height - 4) / 2,
                topLeading: 0,
                bottomLeading: 0,
                topTrailing: 0
              )
              if images.count > 4 {
                Color.black.opacity(0.6)
                  .clipShape(
                    .rect(
                      bottomTrailingRadius: 6
                    )
                  )
                  .allowsHitTesting(false)
                Text("+\(images.count - 4)")
                  .font(.system(size: 22, weight: .bold))
                  .foregroundStyle(.white)
                  .allowsHitTesting(false)
              }
            }
          }
        }
      }
    }
    .aspectRatio(contentMode: .fit)
  }

  private func imageCell(
    index: Int,
    width: CGFloat,
    height: CGFloat,
    topLeading: CGFloat = 14,
    bottomLeading: CGFloat = 14,
    bottomTrailing: CGFloat = 14,
    topTrailing: CGFloat = 14
  ) -> some View {
    Group {
      if index < images.count {
        GalleryImageCell(
          index: index,
          image: images[index],
          width: width,
          height: height,
          topLeading: topLeading,
          bottomLeading: bottomLeading,
          bottomTrailing: bottomTrailing,
          topTrailing: topTrailing,
          animation: animation,
          onSelect: {
            guard let url = URL(string: images[index].url) else { return }
            selectedImage = ImageItem(id: index, url: url)
          }
        )
      }
    }
  }
}

private struct GalleryImageCell: View {
  let index: Int
  let image: ImageModel
  let width: CGFloat
  let height: CGFloat
  let topLeading: CGFloat
  let bottomLeading: CGFloat
  let bottomTrailing: CGFloat
  let topTrailing: CGFloat
  let animation: Namespace.ID
  let onSelect: () -> Void

  @State private var retryID = UUID()

  var body: some View {
    if let url = URL(string: image.url) {
      LazyImage(url: url) { state in
        if let loadedImage = state.image {
          Button(action: onSelect) {
            loadedImage.resizable()
          }
          .buttonStyle(.plain)
        } else if state.error != nil {
          Button {
            retryID = UUID()
          } label: {
            Color.clear
              .background(.thinMaterial)
              .overlay {
                Image(systemName: "arrow.clockwise")
                  .foregroundStyle(.secondary)
              }
              .frame(maxWidth: .infinity, maxHeight: .infinity)
          }
          .buttonStyle(.plain)
        } else {
          ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            #if os(macOS)
              .controlSize(.small)
            #endif
        }
      }
      .processors([.resize(width: width)])
      .id(retryID)
      .aspectRatio(contentMode: .fill)
      .frame(width: width, height: height)
      .clipShape(
        .rect(
          topLeadingRadius: topLeading,
          bottomLeadingRadius: bottomLeading,
          bottomTrailingRadius: bottomTrailing,
          topTrailingRadius: topTrailing
        )
      )
      .contentShape(.rect)
      .modifier(
        TransitionSourceModifier(id: "image-\(index)", namespace: animation)
      )
    }
  }
}

struct ImageItem: Identifiable {
  let id: Int
  let url: URL
}

#Preview("Single Image") {
  let images = [
    ImageModel(
      from:
        ImageDTO(
          imageId: 1,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 0
        )
    )
  ]

  Rectangle().frame(height: 10)
  ImageGallery(images: images)
  Rectangle().frame(height: 10)
}

#Preview("2 Images") {
  let images = [
    ImageModel(
      from:
        ImageDTO(
          imageId: 1,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 0
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 2,
          height: 600,
          width: 800,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 1
        )
    ),
  ]

  Rectangle().frame(height: 10)
  ImageGallery(images: images)
  Rectangle().frame(height: 10)
}

#Preview("3 Images") {
  let images = [
    ImageModel(
      from:
        ImageDTO(
          imageId: 1,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 0
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 2,
          height: 600,
          width: 800,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 1
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 3,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 2
        )
    ),
  ]

  Rectangle().frame(height: 10)
  ImageGallery(images: images)
  Rectangle().frame(height: 10)
}

#Preview("4 Images") {
  let images = [
    ImageModel(
      from:
        ImageDTO(
          imageId: 1,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 0
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 2,
          height: 600,
          width: 800,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 1
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 3,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 2
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 4,
          height: 600,
          width: 800,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 3
        )
    ),
  ]

  Rectangle().frame(height: 10)
  ImageGallery(images: images)
  Rectangle().frame(height: 10)
}

#Preview("5 Images") {
  let images = [
    ImageModel(
      from:
        ImageDTO(
          imageId: 1,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 0
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 2,
          height: 600,
          width: 800,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 1
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 3,
          height: 800,
          width: 600,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 2
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 4,
          height: 600,
          width: 800,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 3
        )
    ),
    ImageModel(
      from:
        ImageDTO(
          imageId: 4,
          height: 600,
          width: 800,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/1/9278fc8a-401b-4145-83bb-ef05d4d52632.jpeg",
          displayOrder: 3
        )
    ),
  ]

  Rectangle().frame(height: 10)
  ImageGallery(images: images)
  Rectangle().frame(height: 10)
}

#Preview("Wide Image") {
  let images = [
    ImageModel(
      from:
        ImageDTO(
          imageId: 1,
          height: 400,
          width: 1200,
          imageBlobUrl:
            "https://splajompy-bucket.nyc3.cdn.digitaloceanspaces.com/development/posts/6/59041497-5dfa-4a8d-b87d-7745bb59f953.jpg",
          displayOrder: 0
        )
    )
  ]

  Rectangle().frame(height: 10)
  ImageGallery(images: images)
  Rectangle().frame(height: 10)
}
