import .arith

@[simp]
lemma val_inversion : ∀ e : Expr, val e → ∃ n : ℕ, e = Expr.Num n :=
  begin
    intros e h,
    cases h with n,
    exact ⟨n, rfl⟩
  end
