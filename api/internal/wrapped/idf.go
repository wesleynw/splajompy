package wrapped

import (
	"cmp"
	"context"
	"fmt"
	"maps"
	"math"
	"slices"
	"strings"
	"time"
	"unicode"

	"splajompy.com/api/v2/internal/db/queries"
)

func (s *Service) ComputeInverseDocumentFrequency(ctx context.Context) error {
	userIds, err := s.querier.WrappedGetAllUserIds(ctx)
	if err != nil {
		return err
	}

	// word -> how many documents does it appear in
	var documentFrequency = make(map[string]int)
	// user -> term -> term frequency
	var termFrequency = make(map[int]map[string]float64)

	for _, userId := range userIds {
		err = s.computeInverseDocumentFrequencyForUser(ctx, userId, documentFrequency, termFrequency)
		if err != nil {
			return err
		}
	}

	documentCount := len(termFrequency)

	// term -> IDF
	var inverseDocumentFrequency = make(map[string]float64)
	for term, documentFreq := range documentFrequency {
		inverseDocumentFrequency[term] = math.Log(float64(documentCount) / float64(documentFreq))
	}

	for _, userId := range userIds {
		if userId != 18 {
			continue
		}

		tfidf := make(map[string]float64)
		for term, termFrequency := range termFrequency[userId] {
			tfidf[term] = termFrequency * inverseDocumentFrequency[term]
		}

		keys := slices.SortedFunc(maps.Keys(tfidf), func(a, b string) int {
			return cmp.Compare(tfidf[b], tfidf[a])
		})

		fmt.Printf("userId: %d\n", userId)
		for _, k := range keys {
			fmt.Printf("t: %s, tfidf: %f\n", k, tfidf[k])
		}

		println()
	}

	return nil
}

func (s *Service) computeInverseDocumentFrequencyForUser(ctx context.Context, userId int, documentFrequency map[string]int, termFrequency map[int]map[string]float64) error {
	cursor := time.Now()
	// term -> count
	terms := make(map[string]int)

	// posts
	for {
		posts, err := s.querier.WrappedGetAllUserPostsWithCursor(ctx, queries.WrappedGetAllUserPostsWithCursorParams{
			UserID: userId,
			Limit:  fetchLimit,
			Cursor: cursor,
		})
		if err != nil {
			return err
		}
		if len(posts) == 0 {
			break
		}

		var lastPost *queries.Post
		for _, post := range posts {
			for word := range strings.FieldsSeq(*post.Text) {
				cleaned := cleanWord(word)
				if cleaned == "" {
					continue
				}
				terms[cleaned]++
			}

			lastPost = &post
		}
		cursor = lastPost.CreatedAt
	}

	cursor = time.Now()

	// comments
	for {
		comments, err := s.querier.WrappedGetAllUserCommentsWithCursor(ctx, queries.WrappedGetAllUserCommentsWithCursorParams{
			UserID: userId,
			Limit:  fetchLimit,
			Cursor: cursor,
		})
		if err != nil {
			return err
		}
		if len(comments) == 0 {
			break
		}

		var lastComment *queries.Comment
		for _, comment := range comments {
			for word := range strings.FieldsSeq(comment.Text) {
				cleaned := cleanWord(word)
				if cleaned == "" {
					continue
				}
				terms[cleaned]++
			}

			lastComment = &comment
		}
		cursor = lastComment.CreatedAt
	}

	documentLength := len(terms)

	if len(terms) > 0 {
		termFrequency[userId] = make(map[string]float64)

		// set term frequency
		for term, count := range terms {
			termFrequency[userId][term] = float64(count) / float64(documentLength)
			documentFrequency[term] += 1
		}
	}

	return nil
}

var stopWords = map[string]bool{
	"the": true, "be": true, "to": true, "of": true, "and": true,
	"a": true, "in": true, "that": true, "have": true, "i": true,
	"it": true, "for": true, "not": true, "on": true, "with": true,
	"he": true, "as": true, "you": true, "do": true, "at": true,
	"this": true, "but": true, "his": true, "by": true, "from": true,
	"they": true, "we": true, "say": true, "her": true, "she": true,
	"or": true, "an": true, "will": true, "my": true, "one": true,
	"all": true, "would": true, "there": true, "their": true, "what": true,
	"so": true, "up": true, "out": true, "if": true, "about": true,
	"who": true, "get": true, "which": true, "go": true, "me": true,
	"is": true, "are": true, "was": true, "were": true, "been": true,
	"has": true, "had": true, "just": true, "like": true, "im": true,
	"its": true, "dont": true, "can": true, "your": true, "no": true,
}

func cleanWord(raw string) string {
	w := strings.ToLower(raw)
	w = strings.TrimFunc(w, func(r rune) bool {
		return !unicode.IsLetter(r) && !unicode.IsNumber(r)
	})

	if w == "" || stopWords[w] {
		return ""
	}

	return w
}
