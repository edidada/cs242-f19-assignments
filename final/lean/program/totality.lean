import .arith
import .inversion
import .evals

theorem totality : ∀ e : Expr, ∃ e' : Expr, val e' ∧ e ↦* e' :=
  begin
    intro e,
    induction e with n op left right ihl ihr,
    { exact ⟨Expr.Num n, val.DNat n, evals.Val _⟩ },
    { rcases ihl with ⟨vl, hl, el⟩,
      rcases ihr with ⟨vr, hr, er⟩,
      rcases val_inversion vl hl with ⟨nl, rfl⟩,
      rcases val_inversion vr hr with ⟨nr, rfl⟩,
      refine ⟨Expr.Num (apply_binop op nl nr), val.DNat _, _⟩,
      exact evals_trans _ _ _ (transitive_left op left (Expr.Num nl) right el)
        (evals_trans _ _ _ (transitive_right op (Expr.Num nl) right (Expr.Num nr) hl er)
          (evals.Step _ _ _ (steps.DOp op nl nr) (evals.Val _))) }
  end
