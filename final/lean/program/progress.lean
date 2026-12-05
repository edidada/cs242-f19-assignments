import .arith
import .inversion

-- Propositions used in the reference solution:
-- val.DNat, or.intro_right, val_inversion, exists.elim, apply_binop, steps.*

-- Tactics used in the reference solution:
-- intros, induction, cases, case, apply, exact simp, existsi

theorem progress : ∀ e : Expr, val e ∨ (∃ e', e ↦ e') :=
  begin
    intro e,
    induction e with n op left right ihl ihr,
    { exact or.inl (val.DNat n) },
    { cases ihl with hl hl,
      { cases ihr with hr hr,
        { cases val_inversion left hl with nl eql,
          subst left,
          cases val_inversion right hr with nr eqr,
          subst right,
          exact or.inr ⟨_, steps.DOp op nl nr⟩ },
        { cases hr with next h,
          exact or.inr ⟨_, steps.DRight op left right next h hl⟩ } },
      { cases hl with next h,
        exact or.inr ⟨_, steps.DLeft op left next right h⟩ } }
  end
