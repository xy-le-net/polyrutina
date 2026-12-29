// Package dispute defines the bodies of dispute and resolve_dispute events
// and applies a keeper's resolution to the event rows in one transaction.
package dispute

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
)

// Ref points at one stored event by its immutable identity and server order.
type Ref struct {
	OriginKey string `json:"origin_key"`
	OriginSeq int64  `json:"origin_seq"`
	GlobalID  int64  `json:"global_id"`
}

// DisputableBody is the body of a server-authored dispute event (type 8).
type DisputableBody struct {
	Action   string `json:"action"`
	Target   Ref    `json:"target"`
	Conflict Ref    `json:"conflict"`
	Reason   string `json:"reason,omitempty"`
}

// Resolution is the outcome of resolve_dispute.
type Resolution string

const (
	KeepExisting Resolution = "keep_existing"
	ApplyNew     Resolution = "apply_new"
	Merge        Resolution = "merge"
	DeadLetter   Resolution = "dead_letter"
)

// AppliedMark records the resolution of a merged event in its record.
type AppliedMark struct {
	By         int64  `json:"by"`
	At         int64  `json:"at"`
	Method     string `json:"method"`
	Resolution int64  `json:"resolution"`
}

// ResolveBody is the body of a keeper's resolve_dispute event (type 8,
// JournalFlag.correction).
type ResolveBody struct {
	Action     string       `json:"action"`
	Resolution Resolution   `json:"resolution"`
	Target     Ref          `json:"target"`
	Conflict   Ref          `json:"conflict"`
	Reason     string       `json:"reason,omitempty"`
	MergedBody string       `json:"merged_body,omitempty"`
	Applied    *AppliedMark `json:"applied,omitempty"`
}

// MarshalDisputable builds the JSON body of a dispute event.
func MarshalDisputable(target, conflict Ref, reason string) (string, error) {
	b, err := json.Marshal(DisputableBody{
		Action:   "disputable",
		Target:   target,
		Conflict: conflict,
		Reason:   reason,
	})
	if err != nil {
		return "", fmt.Errorf("dispute: marshal disputable: %w", err)
	}
	return string(b), nil
}

// MarshalResolve builds the JSON body of a resolve_dispute event.
func MarshalResolve(body ResolveBody) (string, error) {
	body.Action = "resolve_dispute"
	b, err := json.Marshal(body)
	if err != nil {
		return "", fmt.Errorf("dispute: marshal resolve: %w", err)
	}
	return string(b), nil
}

// Valid reports whether the resolution is one of the four known outcomes.
func (r Resolution) Valid() bool {
	switch r {
	case KeepExisting, ApplyNew, Merge, DeadLetter:
		return true
	default:
		return false
	}
}

// Apply performs the row-level effect of a resolution inside tx:
//
//   - keep_existing: nothing changes; the dispute is closed by the record.
//   - apply_new: in one transaction the disputable flag is cleared on the
//     conflicting row and set on the previously effective row.
//   - merge: the conflicting row stays disputable; the merged body lives in
//     the resolution record (projection state), the row body is not rewritten.
//   - dead_letter: nothing changes; the dispute stays open.
func Apply(ctx context.Context, tx pgx.Tx, body ResolveBody) error {
	if !body.Resolution.Valid() {
		return fmt.Errorf("dispute: unknown resolution %q", body.Resolution)
	}
	switch body.Resolution {
	case KeepExisting, DeadLetter:
		return nil
	case ApplyNew:
		return applyNew(ctx, tx, body)
	case Merge:
		// No row rewrite; the conflict row stays muted. The record carries
		// merged_body and the applied mark.
		return nil
	default:
		return nil
	}
}

// applyNew swaps the disputable flag between the previously effective row
// (target) and the conflicting row (conflict) in one transaction, so the
// partial unique index never sees two applied rows with one identity pair.
func applyNew(ctx context.Context, tx pgx.Tx, body ResolveBody) error {
	if body.Target.GlobalID == 0 || body.Conflict.GlobalID == 0 {
		return errors.New("dispute: apply_new needs both target and conflict global_id")
	}
	// Set the conflicting row applied first, then mute the old one, in one
	// transaction. If the first update affects no row, the resolution is stale.
	ct, err := tx.Exec(ctx,
		`update events set disputable = false
		  where global_seq = $1 and disputable = true`,
		body.Conflict.GlobalID,
	)
	if err != nil {
		return fmt.Errorf("dispute: apply_new unmute conflict: %w", err)
	}
	if ct.RowsAffected() != 1 {
		return fmt.Errorf("dispute: apply_new: conflict row %d is not muted", body.Conflict.GlobalID)
	}
	ct, err = tx.Exec(ctx,
		`update events set disputable = true
		  where global_seq = $1 and disputable = false`,
		body.Target.GlobalID,
	)
	if err != nil {
		return fmt.Errorf("dispute: apply_new mute target: %w", err)
	}
	if ct.RowsAffected() != 1 {
		return fmt.Errorf("dispute: apply_new: target row %d is not applied", body.Target.GlobalID)
	}
	return nil
}

// Now is the resolution timestamp helper for the applied mark.
func Now() int64 { return time.Now().Unix() }