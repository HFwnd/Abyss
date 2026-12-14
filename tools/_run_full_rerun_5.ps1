# 全量重跑批驱动：五怪串行 gen→post→oldstrip→verify→compare
$py = "C:\Users\Lenovo\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe"
foreach ($m in "em01", "em02", "em03", "em05", "em06") {
  "==== $m GEN ===="
  & $py D:\Abyss\tools\monster_full_rerun.py gen --mid $m
  if ($LASTEXITCODE -ne 0) { "GEN FAILED $m"; continue }
  "==== $m POST ===="
  & $py D:\Abyss\tools\monster_full_rerun.py post --mid $m
  "==== $m OLDSTRIP ===="
  & $py D:\Abyss\tools\monster_full_rerun.py oldstrip --mid $m
  "==== $m VERIFY ===="
  & $py D:\Abyss\tools\monster_full_rerun.py verify --mid $m
  "==== $m COMPARE ===="
  & $py D:\Abyss\tools\monster_full_rerun.py compare --mid $m
}
"ALL FIVE DONE"
