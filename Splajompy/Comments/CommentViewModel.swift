import PhotosUI
import PostHog
import SwiftUI

enum CommentState {
  case idle
  case loading
  case loaded([DetailedComment])
  case failed(Error)
}

extension CommentsContainerView {
  @MainActor @Observable class ViewModel {
    private let postId: Int
    private var service: CommentServiceProtocol

    private(set) var respondingToComment: DetailedComment?

    var commentSortOrder: String {
      get {
        UserDefaults.standard.string(forKey: "comment_sort_order")
          ?? "Newest First"
      }
      set {
        UserDefaults.standard.set(
          newValue,
          forKey: "comment_sort_order"
        )
      }
    }

    var state: CommentState = .idle
    private(set) var isSubmitting: Bool = false
    var showError: Bool = false
    var errorMessage: String?

    var pendingScrollCommentId: Int?

    var text: NSAttributedString = NSAttributedString(string: "")

    var imageSelection: PhotosPickerItem? = nil {
      didSet {
        cancelUpload()
        if let imageSelection {
          loadAndUpload(item: imageSelection)
        } else {
          imageState = .empty
        }
      }
    }
    var imageState: ImageUploadState = .empty

    var selectedRange: NSRange = NSRange(location: 0, length: 0)

    private let stagingFolder = UUID()
    private var uploadTask: Task<Void, Never>?

    init(
      postId: Int,
      service: CommentServiceProtocol = CommentService()
    ) {
      self.postId = postId
      self.service = service
    }

    func loadComments(useLoadingState: Bool = true) async {
      if useLoadingState {
        state = .loading
      }

      let result = await service.getComments(postId: postId)

      switch result {
      case .success(let fetchedComments):
        let commentTotal =
          fetchedComments.count
          + fetchedComments.reduce(0) { $0 + ($1.children?.count ?? 0) }

        state = .loaded(sortComments(fetchedComments))
      // TODO: impl
      //        postManager.updatePost(
      //          id: postId,
      //          updates: { post in post.commentCount = commentTotal }
      //        )
      case .failure(let error):
        state = .failed(error)
      }
    }

    func toggleLike(for comment: DetailedComment) async {
      guard case .loaded(let currentComments) = state else { return }

      var updatedComments = currentComments

      if let parentCommentId = comment.parentCommentId,
        let parentIndex = updatedComments.firstIndex(where: {
          $0.commentId == parentCommentId
        }),
        let index = updatedComments[parentIndex].children?.firstIndex(where: {
          $0.commentId == comment.commentId
        })
      {
        updatedComments[parentIndex].children?[index].isLiked.toggle()
      } else if let index = updatedComments.firstIndex(where: {
        $0.commentId == comment.commentId
      }) {
        updatedComments[index].isLiked.toggle()
      }

      state = .loaded(updatedComments)

      let result = await service.toggleLike(
        postId: comment.postId,
        commentId: comment.commentId,
        isLiked: comment.isLiked
      )

      if case .failure(_) = result {
        state = .loaded(currentComments)
      }
    }

    private func sortComments(_ comments: [DetailedComment])
      -> [DetailedComment]
    {
      return comments.sorted { comment1, comment2 in
        let date1 = comment1.createdAt
        let date2 = comment2.createdAt

        if commentSortOrder == "Oldest First" {
          return date1 < date2
        } else {
          return date1 > date2
        }
      }
    }

    private func addCommentToList(_ comment: DetailedComment) {
      guard case .loaded(var currentComments) = state else { return }

      var pendingId: Int?
      if let parentId = comment.parentCommentId {
        if let index = currentComments.firstIndex(where: {
          $0.commentId == parentId
        }) {
          var children = currentComments[index].children ?? []
          if commentSortOrder == "Oldest First" {
            children.append(comment)
          } else {
            children.insert(comment, at: 0)
          }
          currentComments[index].children = children
          pendingId = parentId
        }
      } else {
        if commentSortOrder == "Oldest First" {
          currentComments.append(comment)
        } else {
          currentComments.insert(comment, at: 0)
        }
        pendingId = comment.commentId
      }

      withAnimation {
        state = .loaded(currentComments)
      }
      pendingScrollCommentId = pendingId
    }

    func submitComment() async -> Bool {
      let text = text.string.trimmingCharacters(
        in: .whitespacesAndNewlines
      )
      await uploadTask?.value

      let hasImage = imageState.hasPhoto
      guard !text.isEmpty || hasImage else { return false }

      let imageData: ImageData? =
        if case .uploaded(_, let data) = imageState { data } else { nil }
      guard !hasImage || imageData != nil else {
        errorMessage = "Image upload failed. Please retry or remove the image."
        showError = true
        return false
      }

      isSubmitting = true
      defer { isSubmitting = false }

      let result = await service.addComment(
        postId: postId,
        commentId: respondingToComment?.commentId,
        text: text,
        imageData: imageData
      )

      switch result {
      case .success(let newComment):
        if respondingToComment?.commentId != nil {
          PostHogSDK.shared.capture("comment_reply_created")
        } else {
          PostHogSDK.shared.capture("comment_created")
        }

        withAnimation {
          self.respondingToComment = nil
        }

        addCommentToList(newComment)
        resetInputState()

        // TODO: impl
        //        postManager.updatePost(id: postId) { post in
        //          post.commentCount += 1
        //        }

        return true
      case .failure(let error):
        print("Error adding comment: \(error.localizedDescription)")
        errorMessage = error.localizedDescription
        showError = true
        return false
      }
    }

    func resetInputState() {
      text = NSAttributedString(string: "")
      imageSelection = nil
      selectedRange = NSRange(location: 0, length: 0)
      withAnimation {
        respondingToComment = nil
      }
    }

    func deleteComment(_ comment: DetailedComment) async {
      guard case .loaded(let originalComments) = state else { return }

      var updatedComments = originalComments

      if let index = updatedComments.firstIndex(where: {
        $0.commentId == comment.commentId
      }) {
        updatedComments.remove(at: index)
      } else if let index = updatedComments.firstIndex(where: {
        $0.commentId == comment.parentCommentId
      }) {
        updatedComments[index].children?.removeAll(where: {
          $0.commentId == comment.commentId
        })
      } else {
        return
      }

      withAnimation {
        state = .loaded(updatedComments)
      }

      // TODO: impl
      //      postManager.updatePost(id: postId) { post in
      //        post.commentCount -= 1
      //      }

      let result = await service.deleteComment(commentId: comment.commentId)

      if case .failure(_) = result {
        withAnimation {
          state = .loaded(originalComments)
        }

        // TODO: impl
        //        postManager.updatePost(id: postId) { post in
        //          post.commentCount += 1
        //        }
      }
    }

    func retryImage() {
      if let imageSelection {
        cancelUpload()
        loadAndUpload(item: imageSelection)
      }
    }

    func retryUpload() {
      guard case .uploadFailed(let image) = imageState else { return }
      startUpload(image: image)
    }

    func stageCommentReply(to comment: DetailedComment) {
      guard case .loaded(let currentComments) = state else { return }

      if let parentId = comment.parentCommentId,
        let index = currentComments.firstIndex(where: {
          $0.commentId == parentId
        })
      {
        self.respondingToComment = currentComments[index]
      } else {
        respondingToComment = comment
      }
    }

    func unstageCommentReply() {
      respondingToComment = nil
    }

    private func cancelUpload() {
      uploadTask?.cancel()
      uploadTask = nil
    }

    private func loadAndUpload(item: PhotosPickerItem) {
      imageState = .loadingPhoto

      let folder = stagingFolder
      uploadTask = Task {
        let data: Data?
        do {
          data = try await item.loadTransferable(type: Data.self)
        } catch {
          guard !Task.isCancelled else { return }
          self.imageState = .photoFailed
          self.uploadTask = nil
          return
        }
        guard !Task.isCancelled else { return }
        guard let data, let image = PlatformImage(data: data) else {
          self.imageState = data == nil ? .empty : .photoFailed
          self.uploadTask = nil
          return
        }
        self.imageState = .uploading(image)
        let imageData = await uploadImageData(image, folder: folder)
        guard !Task.isCancelled else { return }
        self.imageState =
          if let imageData { .uploaded(image, imageData) } else {
            .uploadFailed(image)
          }
        self.uploadTask = nil
      }
    }

    private func startUpload(image: PlatformImage) {
      uploadTask?.cancel()
      imageState = .uploading(image)

      let folder = stagingFolder
      uploadTask = Task {
        let imageData = await uploadImageData(image, folder: folder)
        guard !Task.isCancelled else { return }
        self.imageState =
          if let imageData { .uploaded(image, imageData) } else {
            .uploadFailed(image)
          }
        self.uploadTask = nil
      }
    }
  }
}
