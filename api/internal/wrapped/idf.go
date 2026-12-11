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
		if userId != 413 {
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
	termCount := 0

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
				termCount++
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
				termCount++
				terms[cleaned]++
			}

			lastComment = &comment
		}
		cursor = lastComment.CreatedAt
	}

	if len(terms) > 0 {
		termFrequency[userId] = make(map[string]float64)

		// set term frequency
		for term, count := range terms {
			termFrequency[userId][term] = float64(count) / float64(termCount)
			documentFrequency[term] += 1
		}
	}

	return nil
}

var stopWords = map[string]bool{
	"a": true, "an": true, "the": true, "this": true, "that": true, "these": true, "those": true,
	"some": true, "any": true, "each": true, "every": true, "all": true, "both": true,
	"few": true, "more": true, "most": true, "other": true, "such": true, "own": true, "same": true,

	"i": true, "me": true, "my": true, "myself": true,
	"you": true, "your": true, "yours": true, "yourself": true, "yourselves": true,
	"he": true, "him": true, "his": true, "himself": true,
	"she": true, "her": true, "hers": true, "herself": true,
	"it": true, "its": true, "itself": true,
	"we": true, "us": true, "our": true, "ours": true, "ourselves": true,
	"they": true, "them": true, "their": true, "theirs": true, "themselves": true,
	"what": true, "which": true, "who": true, "whom": true, "whose": true,

	"am": true, "is": true, "are": true, "was": true, "were": true, "be": true, "been": true, "being": true,
	"have": true, "has": true, "had": true, "having": true,
	"do": true, "does": true, "did": true, "doing": true,
	"can": true, "could": true, "will": true, "would": true, "shall": true, "should": true,
	"may": true, "might": true, "must": true,

	"and": true, "but": true, "if": true, "or": true, "because": true, "as": true, "until": true,
	"while": true, "of": true, "at": true, "by": true, "for": true, "with": true, "about": true,
	"against": true, "between": true, "into": true, "through": true, "during": true, "before": true,
	"after": true, "above": true, "below": true, "to": true, "from": true, "up": true, "down": true,
	"in": true, "out": true, "on": true, "off": true, "over": true, "under": true, "again": true,
	"further": true, "then": true, "once": true, "than": true, "so": true, "nor": true,

	"here": true, "there": true, "when": true, "where": true, "why": true, "how": true,
	"too": true, "very": true, "just": true, "now": true, "like": true, "really": true, "literally": true,

	"im": true, "ive": true, "id": true, "ill": true,
	"youre": true, "youve": true, "youd": true, "youll": true,
	"hes": true, "hed": true, "hell": true, "shes": true, "shed": true, "shell": true,
	"weve": true, "wed": true, "well": true, "theyre": true, "theyve": true, "theyd": true, "theyll": true,
	"thats": true, "whats": true, "heres": true, "theres": true, "whos": true,
	"dont": true, "doesnt": true, "didnt": true, "cant": true, "couldnt": true, "wont": true, "wouldnt": true,
	"isnt": true, "arent": true, "wasnt": true, "werent": true, "hasnt": true, "havent": true, "hadnt": true,

	"u": true, "ur": true, "urs": true, "r": true, "y": true, "n": true, "b": true, "c": true, "v": true,
	"bc": true, "bcs": true, "cuz": true, "coz": true, "cause": true,
	"tho": true, "though": true, "thru": true, "plz": true, "pls": true, "thx": true, "ty": true,
	"idk": true, "idc": true, "ikr": true, "imo": true, "imho": true, "tbh": true, "ngl": true, "fyi": true,
	"rn": true, "atm": true, "irl": true, "btw": true, "nvm": true, "smh": true, "fomo": true,
	"af": true, "asf": true, "lowkey": true, "highkey": true, "fr": true, "ong": true, "bro": true, "bruh": true,
	"lol": true, "lmao": true, "lmfao": true, "rofl": true, "omg": true, "omfg": true, "wtf": true, "wth": true,
	"ya": true, "yeah": true, "yep": true, "yup": true, "nah": true, "nope": true,
	"ok": true, "okay": true, "k": true, "kk": true, "oh": true, "uh": true, "um": true, "hmm": true,
	"rt": true, "amp": true, "dm": true, "via": true, "vs": true, "etc": true,
}

func cleanWord(raw string) string {
	w := strings.ToLower(strings.TrimSpace(raw))

	if strings.HasPrefix(w, "@") || strings.HasPrefix(w, "http://") || strings.HasPrefix(w, "https://") {
		return ""
	}

	w = strings.ReplaceAll(w, "'", "")
	w = strings.ReplaceAll(w, "’", "")

	w = strings.TrimFunc(w, func(r rune) bool {
		return !unicode.IsLetter(r) && !unicode.IsNumber(r)
	})

	if w == "" || stopWords[w] {
		return ""
	}

	return w
}
