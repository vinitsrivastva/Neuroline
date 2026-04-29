#!/bin/bash

echo "🎨 Applying Voice Capture Screen Redesign..."
echo ""

cd "$(dirname "$0")"

# Check if files exist
echo "✅ Checking new design files..."
files=(
    "Neuroline/VoiceOrbView.swift"
    "Neuroline/GlassStatusCard.swift"
    "Neuroline/VoiceCaptureView_Redesigned.swift"
    "Neuroline/NeurolineTheme+DarkMode.swift"
)

all_exist=true
for file in "${files[@]}"; do
    if [ ! -f "$file" ]; then
        echo "❌ Missing: $file"
        all_exist=false
    else
        echo "   ✓ $file"
    fi
done

if [ "$all_exist" = false ]; then
    echo ""
    echo "❌ Some design files are missing. Please check the files."
    exit 1
fi

echo ""
echo "✅ All design files present"
echo ""

# Check if integration is already done
if grep -q "VoiceCaptureView_Redesigned" "Neuroline/NeurolineMobileAppView.swift"; then
    echo "✅ Integration already complete in NeurolineMobileAppView.swift"
else
    echo "⚠️  NeurolineMobileAppView.swift not yet updated"
    echo "   It should use VoiceCaptureView_Redesigned() instead of VoiceCaptureView()"
fi

echo ""
echo "🔨 Building app..."
echo ""

# Clean build folder
xcodebuild clean -project Neuroline.xcodeproj -scheme Neuroline > /dev/null 2>&1

# Build for simulator (faster than device build)
xcodebuild -project Neuroline.xcodeproj \
           -scheme Neuroline \
           -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
           build

build_status=$?

echo ""
if [ $build_status -eq 0 ]; then
    echo "✅ Build successful!"
    echo ""
    echo "📱 Next steps:"
    echo "   1. Open Neuroline.xcodeproj in Xcode"
    echo "   2. Run the app (⌘R)"
    echo "   3. You should see the new premium voice capture design!"
    echo ""
    echo "💡 If you don't see changes:"
    echo "   - Clean build folder in Xcode (⌘⇧K)"
    echo "   - Reset simulator (Device > Erase All Content and Settings)"
    echo "   - Check that all 4 new files are in the Neuroline group in Xcode"
else
    echo "❌ Build failed"
    echo ""
    echo "🔍 Troubleshooting:"
    echo "   1. Open Neuroline.xcodeproj in Xcode"
    echo "   2. Check for compilation errors"
    echo "   3. Make sure all new files appear in Project Navigator"
    echo "   4. If files have @ icon, right-click > Add to Target > Neuroline"
    exit 1
fi
