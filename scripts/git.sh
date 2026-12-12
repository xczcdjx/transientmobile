# 先确认没有未提交改动
git status

git switch main
git pull --ff-only origin main

# 替换成 dev 分支里的该文件
git restore --source=dev -- .github/workflows/desktop-build.yml

# 检查、提交、推送
git diff -- .github/workflows/desktop-build.yml
git add .github/workflows/desktop-build.yml
git commit -m "更新桌面打包工作流"
git push origin main

# 切回开发分支
git switch dev