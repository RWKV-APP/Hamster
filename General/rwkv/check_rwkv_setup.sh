#!/bin/bash

# RWKV Integration Setup Checker
# 检查 RWKV 集成所需的文件和配置

echo "=========================================="
echo "   RWKV Integration Setup Checker"
echo "=========================================="
echo ""

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 检查函数
check_file() {
    if [ -f "$1" ]; then
        echo -e "${GREEN}✓${NC} Found: $1"
        return 0
    else
        echo -e "${RED}✗${NC} Missing: $1"
        return 1
    fi
}

check_dir() {
    if [ -d "$1" ]; then
        echo -e "${GREEN}✓${NC} Found directory: $1"
        return 0
    else
        echo -e "${RED}✗${NC} Missing directory: $1"
        return 1
    fi
}

# 切换到项目根目录
cd "$(dirname "$0")/../.." || exit 1
PROJECT_ROOT=$(pwd)
echo "Project root: $PROJECT_ROOT"
echo ""

# 1. 检查头文件
echo "1. Checking header files..."
check_file "General/rwkv/rwkv_mobile.h"
check_file "General/rwkv/Hamster-Bridging-Header.h"
echo ""

# 2. 检查 Swift 文件
echo "2. Checking Swift files..."
check_file "General/rwkv/RWKVInference.swift"
check_file "General/rwkv/RWKVInferenceManager.swift"
check_file "General/Rime/RimeContext+RWKV.swift"
echo ""

# 3. 检查静态库
echo "3. Checking static libraries..."
check_file "General/rwkv/librwkv_mobile.a"
check_file "General/rwkv/libncnn.a"
check_file "General/rwkv/libMLXModelFFI.a"

# 检查静态库架构
if [ -f "General/rwkv/librwkv_mobile.a" ]; then
    echo ""
    echo "   Library architecture:"
    lipo -info General/rwkv/librwkv_mobile.a 2>/dev/null || file General/rwkv/librwkv_mobile.a
    
    # 检查是否为 iOS 架构
    if lipo -info General/rwkv/librwkv_mobile.a 2>/dev/null | grep -q "arm64"; then
        if file General/rwkv/librwkv_mobile.a | grep -q "Mach-O.*arm64"; then
            # 检查是否为 iOS
            if file General/rwkv/librwkv_mobile.a | grep -q "iOS"; then
                echo -e "   ${GREEN}✓${NC} iOS arm64 architecture detected"
            else
                echo -e "   ${YELLOW}⚠${NC} arm64 detected but may be macOS, not iOS"
                echo -e "   ${YELLOW}→${NC} You may need to recompile for iOS"
            fi
        fi
    else
        echo -e "   ${RED}✗${NC} iOS arm64 architecture not found"
        echo -e "   ${YELLOW}→${NC} Please recompile libraries for iOS platform"
    fi
fi
echo ""

# 4. 检查模型文件
echo "4. Checking model files..."
check_file "General/rwkv/rwkv-ime_L6D512_260107.gguf"
if [ -f "General/rwkv/rwkv-ime_L6D512_260107.gguf" ]; then
    SIZE=$(du -h "General/rwkv/rwkv-ime_L6D512_260107.gguf" | cut -f1)
    echo "   Model size: $SIZE"
fi

check_file "General/rwkv/rwkv_vocab_ime.txt"
if [ -f "General/rwkv/rwkv_vocab_ime.txt" ]; then
    LINES=$(wc -l < "General/rwkv/rwkv_vocab_ime.txt")
    echo "   Vocab lines: $LINES"
fi
echo ""

# 5. 检查 Xcode 项目配置
echo "5. Checking Xcode project configuration..."
if [ -f "Hamster.xcodeproj/project.pbxproj" ]; then
    echo -e "${GREEN}✓${NC} Found Hamster.xcodeproj"
    
    # 检查桥接头文件是否在项目中
    if grep -q "Hamster-Bridging-Header.h" "Hamster.xcodeproj/project.pbxproj"; then
        echo -e "${GREEN}✓${NC} Bridging header referenced in project"
    else
        echo -e "${YELLOW}⚠${NC} Bridging header not found in project"
        echo -e "   ${YELLOW}→${NC} You need to add it to Build Settings"
    fi
    
    # 检查 Swift 文件是否在项目中
    if grep -q "RWKVInference.swift" "Hamster.xcodeproj/project.pbxproj"; then
        echo -e "${GREEN}✓${NC} RWKVInference.swift in project"
    else
        echo -e "${YELLOW}⚠${NC} RWKVInference.swift not in project"
    fi
    
    if grep -q "RWKVInferenceManager.swift" "Hamster.xcodeproj/project.pbxproj"; then
        echo -e "${GREEN}✓${NC} RWKVInferenceManager.swift in project"
    else
        echo -e "${YELLOW}⚠${NC} RWKVInferenceManager.swift not in project"
    fi
    
    # 检查静态库是否在项目中
    if grep -q "librwkv_mobile.a" "Hamster.xcodeproj/project.pbxproj"; then
        echo -e "${GREEN}✓${NC} librwkv_mobile.a linked in project"
    else
        echo -e "${YELLOW}⚠${NC} librwkv_mobile.a not linked"
        echo -e "   ${YELLOW}→${NC} You need to add it to Link Binary With Libraries"
    fi
else
    echo -e "${RED}✗${NC} Hamster.xcodeproj not found"
fi
echo ""

# 6. 检查代码集成
echo "6. Checking code integration..."
if grep -q "initializeRWKV" "General/Lab/Keybaord/KeyboardViewController.swift" 2>/dev/null; then
    echo -e "${GREEN}✓${NC} RWKV initialization code found in KeyboardViewController"
else
    echo -e "${YELLOW}⚠${NC} RWKV initialization not found in KeyboardViewController"
fi

if grep -q "updateSuggestionsWithRWKV" "General/Lab/Keybaord/KeyboardViewController.swift" 2>/dev/null; then
    echo -e "${GREEN}✓${NC} RWKV prediction code found in KeyboardViewController"
else
    echo -e "${YELLOW}⚠${NC} RWKV prediction code not found in KeyboardViewController"
fi

if grep -q "resetRWKVState" "General/Rime/RimeContext.swift" 2>/dev/null; then
    echo -e "${GREEN}✓${NC} RWKV reset code found in RimeContext"
else
    echo -e "${YELLOW}⚠${NC} RWKV reset code not found in RimeContext"
fi
echo ""

# 总结
echo "=========================================="
echo "   Summary"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. ${YELLOW}Open Hamster.xcodeproj in Xcode${NC}"
echo "2. ${YELLOW}Configure Bridging Header in Build Settings${NC}"
echo "   Path: General/rwkv/Hamster-Bridging-Header.h"
echo "3. ${YELLOW}Add static libraries to HamsterKeyboard target${NC}"
echo "4. ${YELLOW}Add model files to Copy Bundle Resources${NC}"
echo "5. ${YELLOW}Build and test on device or simulator${NC}"
echo ""
echo "For detailed instructions, see:"
echo "General/rwkv/README_RWKV_INTEGRATION.md"
echo ""
