#!/bin/bash

echo "🧹 Cleaning Xcode build cache..."

# 清理项目构建文件夹
echo "Cleaning build folder..."
rm -rf /Users/chenqi/Hamster/build/

# 清理 DerivedData
echo "Cleaning DerivedData..."
rm -rf ~/Library/Developer/Xcode/DerivedData/Hamster-*

echo "✅ Clean complete!"
echo ""
echo "Next steps:"
echo "1. Open Hamster.xcodeproj in Xcode"
echo "2. Press Cmd+Shift+K (Clean Build Folder)"
echo "3. Press Cmd+B to rebuild"
