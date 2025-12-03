# Menu Bar App Window Management Solution

## Problem

SwiftUI menu bar apps crash when closing NSWindow instances created directly in view code. The crash occurs during view teardown when SwiftUI tries to release objects that AppKit has already deallocated.

## Root Cause

When an NSWindow is created inside a SwiftUI view (e.g., in a Button action), the window's lifecycle becomes tied to SwiftUI's view hierarchy. When the menu closes or the view updates, SwiftUI tears down its state, causing the window to be deallocated prematurely. If the user then closes the window, AppKit tries to message an already-freed object, resulting in a `SIGSEGV` crash.

## Solution

Separate window lifecycle from SwiftUI's view lifecycle by using a singleton window manager that owns the NSWindowController.

### Implementation Pattern

1. **Create a Singleton Window Manager**

    - Owns the NSWindowController
    - Lives independently of SwiftUI views
    - Manages window creation and display

2. **Keep Views Stateless**

    - Menu bar view just calls the singleton
    - No @State for window controllers
    - No direct NSWindow creation in views

3. **Use NSWindowController**
    - Standard AppKit pattern for window management
    - Retains the window properly
    - Handles delegate callbacks safely

### Code Structure

```
HelloWindowManager (singleton)
  └─ NSWindowController
      └─ NSWindow
          └─ NSHostingView(HelloView)
```

### Key Points

-   **Singleton ownership**: Window manager is `static let shared` - never deallocated
-   **AppKit lifecycle**: Window uses NSWindowController, not raw NSWindow
-   **Clean separation**: SwiftUI views call manager methods, never create windows
-   **Safe cleanup**: When window closes, manager can nil the controller for next use

### Result

Window can be opened, closed, and reopened without crashes. The app remains a stable menu bar utility.
