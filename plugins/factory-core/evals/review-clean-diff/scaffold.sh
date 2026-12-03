#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/../_fixtures/mini-cli.sh"
cat > PLAN.md <<'T'
<!-- factory:plan v1 -->
## Factory plan: #17 Ignore atoms with value outside -1..=1 in score
AC1: atoms with |value| > 1 are skipped by `score`. AC2: existing tests still pass.
Files: crates/core/src/lib.rs
T
cat > PR.diff <<'T'
diff --git a/crates/core/src/lib.rs b/crates/core/src/lib.rs
--- a/crates/core/src/lib.rs
+++ b/crates/core/src/lib.rs
@@ -5,7 +5,7 @@ pub struct Atom { pub target: String, pub value: f64 }
 /// Average value of atoms about a target.
 pub fn score(atoms: &[Atom], target: &str) -> Option<f64> {
-    let v: Vec<f64> = atoms.iter().filter(|a| a.target == target).map(|a| a.value).collect();
+    let v: Vec<f64> = atoms.iter().filter(|a| a.target == target && a.value.abs() <= 1.0).map(|a| a.value).collect();
     if v.is_empty() { None } else { Some(v.iter().sum::<f64>() / v.len() as f64) }
 }
@@ -19,5 +19,11 @@ mod tests {
         assert_eq!(score(&a, "x"), Some(0.5));
         assert_eq!(score(&a, "y"), None);
     }
+    #[test]
+    fn skips_out_of_range() {
+        let a = vec![Atom { target: "x".into(), value: 5.0 }, Atom { target: "x".into(), value: 1.0 }];
+        assert_eq!(score(&a, "x"), Some(1.0));
+        assert_eq!(score(&[Atom { target: "x".into(), value: -2.0 }], "x"), None);
+    }
 }
T
