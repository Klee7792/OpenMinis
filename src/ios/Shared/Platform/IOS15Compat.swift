//
//  IOS15Compat.swift
//  Minis
//
//  Small iOS 15 backports for APIs the app was written against as iOS 16
//  baseline. Everything here keeps the native behaviour on iOS 16+ and falls
//  back to an equivalent (or gracefully degraded) implementation on iOS 15.
//

import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

// MARK: - LabeledContent (iOS 16+)

/// Drop-in replacement for SwiftUI's `LabeledContent`.
/// iOS 16+ renders the native view; iOS 15 uses the same two-column layout
/// (label leading, value/content trailing, secondary colour).
struct CompatLabeledContent<Label: View, Content: View>: View {
    private let label: Label
    private let content: Content

    init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(titleKey)
        self.content = content()
    }

    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(String(title))
        self.content = content()
    }

    init(_ titleKey: LocalizedStringKey, value: some StringProtocol) where Label == Text, Content == Text {
        self.label = Text(titleKey)
        self.content = Text(String(value))
    }

    init<S: StringProtocol>(_ title: S, value: some StringProtocol) where Label == Text, Content == Text {
        self.label = Text(String(title))
        self.content = Text(String(value))
    }

    init(value: some StringProtocol, @ViewBuilder label: () -> Label) where Content == Text {
        self.label = label()
        self.content = Text(String(value))
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            label
            Spacer(minLength: 8)
            content
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Presentation detents / drag indicator (iOS 16+)

/// Backport-friendly stand-in for `SwiftUI.PresentationDetent`.
struct CompatPresentationDetent: Hashable {
    enum Kind: Hashable {
        case medium
        case large
        case fraction(CGFloat)
        case height(CGFloat)
    }

    let kind: Kind

    private init(kind: Kind) { self.kind = kind }

    static let medium = CompatPresentationDetent(kind: .medium)
    static let large = CompatPresentationDetent(kind: .large)

    static func fraction(_ value: CGFloat) -> CompatPresentationDetent {
        CompatPresentationDetent(kind: .fraction(value))
    }

    static func height(_ value: CGFloat) -> CompatPresentationDetent {
        CompatPresentationDetent(kind: .height(value))
    }

    @available(iOS 16.0, *)
    var native: PresentationDetent {
        switch kind {
        case .medium: return .medium
        case .large: return .large
        case .fraction(let v): return .fraction(v)
        case .height(let v): return .height(v)
        }
    }

    @available(iOS 16.0, *)
    init(native: PresentationDetent) {
        if native == .medium {
            self = .medium
        } else if native == .large {
            self = .large
        } else if native == .fraction(0.5) {
            self = .medium
        } else {
            self = .medium
        }
    }
}

extension View {
    @ViewBuilder
    func compatPresentationDetents(_ detents: Set<CompatPresentationDetent>) -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDetents(Set(detents.map { $0.native }))
        } else {
            // iOS 15 has no sheet detents; sheets are full-height by default.
            self
        }
    }

    @ViewBuilder
    func compatPresentationDetents(_ detents: Set<CompatPresentationDetent>,
                                  selection: Binding<CompatPresentationDetent>) -> some View {
        if #available(iOS 16.0, *) {
            let nativeSelection = Binding<PresentationDetent>(
                get: { selection.wrappedValue.native },
                set: { newValue in
                    if newValue == .medium { selection.wrappedValue = .medium }
                    else if newValue == .large { selection.wrappedValue = .large }
                }
            )
            self.presentationDetents(Set(detents.map { $0.native }), selection: nativeSelection)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatPresentationDragIndicator(_ visibility: Visibility) -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDragIndicator(visibility)
        } else {
            self
        }
    }
}

// MARK: - onGeometryChange (iOS 16+)

private struct CompatGeometryChangePreferenceKey<T: Equatable>: PreferenceKey {
    static var defaultValue: T? { nil }

    static func reduce(value: inout T?, nextValue: () -> T?) {
        if let next = nextValue() { value = next }
    }
}

private struct CompatGeometryChangeModifier<Content: View, T: Equatable>: View {
    let content: Content
    let transform: (GeometryProxy) -> T
    let action: (T) -> Void
    @State private var lastValue: T?

    @ViewBuilder
    var body: some View {
        if #available(iOS 16.0, *) {
            content.onGeometryChange(for: T.self, of: transform, action: action)
        } else {
            content.background {
                GeometryReader { proxy in
                    Color.clear
                        .preference(key: CompatGeometryChangePreferenceKey<T>.self, value: transform(proxy))
                }
                .onPreferenceChange(CompatGeometryChangePreferenceKey<T>.self) { newValue in
                    guard let value = newValue, lastValue != value else { return }
                    lastValue = value
                    action(value)
                }
            }
        }
    }
}

extension View {
    func compatOnGeometryChange<T: Equatable>(
        for type: T.Type = T.self,
        of transform: @escaping (GeometryProxy) -> T,
        action: @escaping (T) -> Void
    ) -> some View {
        CompatGeometryChangeModifier(content: self, transform: transform, action: action)
    }
}

// MARK: - AnyShape / UnevenRoundedRectangle (iOS 16+)

/// Minimal backport of `SwiftUI.AnyShape`.
struct CompatAnyShape: Shape {
    private let pathBuilder: (CGRect) -> Path

    init<S: Shape>(_ shape: S) {
        pathBuilder = { shape.path(in: $0) }
    }

    func path(in rect: CGRect) -> Path {
        pathBuilder(rect)
    }
}

/// Minimal backport of `SwiftUI.UnevenRoundedRectangle`.
struct CompatUnevenRoundedRectangle: Shape {
    var topLeadingRadius: CGFloat = 0
    var bottomLeadingRadius: CGFloat = 0
    var bottomTrailingRadius: CGFloat = 0
    var topTrailingRadius: CGFloat = 0
    var style: RoundedCornerStyle = .continuous

    init(topLeadingRadius: CGFloat = 0,
         bottomLeadingRadius: CGFloat = 0,
         bottomTrailingRadius: CGFloat = 0,
         topTrailingRadius: CGFloat = 0,
         style: RoundedCornerStyle = .continuous) {
        self.topLeadingRadius = topLeadingRadius
        self.bottomLeadingRadius = bottomLeadingRadius
        self.bottomTrailingRadius = bottomTrailingRadius
        self.topTrailingRadius = topTrailingRadius
        self.style = style
    }

    func path(in rect: CGRect) -> Path {
        let maxRadius = min(rect.width, rect.height) / 2
        let tl = min(topLeadingRadius, maxRadius)
        let tr = min(topTrailingRadius, maxRadius)
        let bl = min(bottomLeadingRadius, maxRadius)
        let br = min(bottomTrailingRadius, maxRadius)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
        if tr > 0 {
            path.addArc(center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr),
                        radius: tr, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
        if br > 0 {
            path.addArc(center: CGPoint(x: rect.maxX - br, y: rect.maxY - br),
                        radius: br, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        }
        path.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
        if bl > 0 {
            path.addArc(center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl),
                        radius: bl, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
        if tl > 0 {
            path.addArc(center: CGPoint(x: rect.minX + tl, y: rect.minY + tl),
                        radius: tl, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - NavigationStack (iOS 16+) with iOS 15 fallback

/// Plain `NavigationStack { ... }` replacement: native on iOS 16+, a stacked
/// `NavigationView` on iOS 15 (the modal wrappers in the app only need a root
/// view + closure-based NavigationLinks).
struct CompatNavigationStack<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    @ViewBuilder
    var body: some View {
        if #available(iOS 16.0, *) {
            SwiftUI.NavigationStack { content }
        } else {
            NavigationView { content }
                .navigationViewStyle(StackNavigationViewStyle())
        }
    }
}

/// `NavigationStack(path:)` replacement driven by a plain `[Element]` array.
/// iOS 16+ bridges the array to a native `NavigationPath`; iOS 15 drives a
/// `NavigationView` through hidden `NavigationLink(isActive:)` rows.
struct CompatPathNavigationStack<Element: Hashable & Codable, Root: View, Destination: View>: View {
    @Binding var path: [Element]
    private let root: Root
    private let destination: (Element) -> Destination

    init(path: Binding<[Element]>,
         @ViewBuilder root: () -> Root,
         @ViewBuilder destination: @escaping (Element) -> Destination) {
        self._path = path
        self.root = root()
        self.destination = destination
    }

    @ViewBuilder
    var body: some View {
        if #available(iOS 16.0, *) {
            nativeStack
        } else {
            legacyStack
        }
    }

    @available(iOS 16.0, *)
    private var nativeStack: some View {
        SwiftUI.NavigationStack(path: nativeBinding) {
            root.navigationDestination(for: Element.self, destination: destination)
        }
    }

    private var legacyStack: some View {
        NavigationView {
            root
                .background(
                    CompatLegacyPathLinkHost(path: $path, destination: destination)
                        .frame(width: 0, height: 0)
                        .hidden()
                )
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    @available(iOS 16.0, *)
    private var nativeBinding: Binding<SwiftUI.NavigationPath> {
        Binding(
            get: {
                var np = SwiftUI.NavigationPath()
                for element in path { np.append(element) }
                return np
            },
            set: { newValue in
                path = Self.elements(from: newValue)
            }
        )
    }

    @available(iOS 16.0, *)
    private static func elements(from navigationPath: SwiftUI.NavigationPath) -> [Element] {
        guard let codable = navigationPath.codable,
              let data = try? JSONEncoder().encode(codable),
              let flat = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        var out: [Element] = []
        var i = 1
        while i < flat.count {
            if let element = try? JSONDecoder().decode(Element.self, from: Data(flat[i].utf8)) {
                out.append(element)
            }
            i += 2
        }
        return Array(out.reversed())
    }
}

private struct CompatLegacyPathLinkHost<Element: Hashable, Destination: View>: View {
    @Binding var path: [Element]
    let destination: (Element) -> Destination
    let depth: Int

    init(path: Binding<[Element]>, destination: @escaping (Element) -> Destination, depth: Int = 0) {
        self._path = path
        self.destination = destination
        self.depth = depth
    }

    @ViewBuilder
    var body: some View {
        if depth < path.count {
            let element = path[depth]
            NavigationLink(
                isActive: Binding(
                    get: { depth < path.count },
                    set: { active in
                        guard !active, depth < path.count else { return }
                        path.removeSubrange(depth...)
                    }
                ),
                destination: {
                    destination(element)
                        .id(element)
                        .background(
                            CompatLegacyPathLinkHost(path: $path, destination: destination, depth: depth + 1)
                                .frame(width: 0, height: 0)
                                .hidden()
                        )
                },
                label: { EmptyView() }
            )
        }
    }
}

// MARK: - UIHostingConfiguration (iOS 16+)

/// Drop-in wrapper for `UIHostingConfiguration` used by the message-list
/// collection cells: iOS 16+ delegates to the native configuration, iOS 15
/// hosts the same SwiftUI content in a `UIHostingController`.
struct CompatHostingConfiguration<Content: View>: UIContentConfiguration {
    let contentBuilder: () -> Content
    var minWidth: CGFloat?
    var minHeight: CGFloat?
    var marginEdges: Edge.Set = .all
    var marginLength: CGFloat?

    init(@ViewBuilder content: @escaping () -> Content) {
        self.contentBuilder = content
    }

    func minSize(width: CGFloat? = nil, height: CGFloat? = nil) -> Self {
        var copy = self
        copy.minWidth = width
        copy.minHeight = height
        return copy
    }

    func margins(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> Self {
        var copy = self
        copy.marginEdges = edges
        copy.marginLength = length
        return copy
    }

    func makeContentView() -> UIView & UIContentView {
        if #available(iOS 16.0, *) {
            let native = UIHostingConfiguration { contentBuilder() }
                .minSize(width: minWidth, height: minHeight)
                .margins(marginEdges, marginLength ?? 0)
            return native.makeContentView()
        }
        return CompatHostingContentView(configuration: self)
    }

    func updated(for state: UIConfigurationState) -> Self {
        self
    }
}

final class CompatHostingContentView<Content: View>: UIView, UIContentView {
    private let hostingController: UIHostingController<Content>
    private var currentConfiguration: CompatHostingConfiguration<Content>

    init(configuration: CompatHostingConfiguration<Content>) {
        self.currentConfiguration = configuration
        self.hostingController = UIHostingController(rootView: configuration.contentBuilder())
        super.init(frame: .zero)
        backgroundColor = .clear
        let hosted = hostingController.view!
        hosted.backgroundColor = .clear
        hosted.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hosted)
        NSLayoutConstraint.activate([
            hosted.leadingAnchor.constraint(equalTo: leadingAnchor),
            hosted.trailingAnchor.constraint(equalTo: trailingAnchor),
            hosted.topAnchor.constraint(equalTo: topAnchor),
            hosted.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var configuration: UIContentConfiguration {
        get { currentConfiguration }
        set {
            guard let config = newValue as? CompatHostingConfiguration<Content> else { return }
            currentConfiguration = config
            hostingController.rootView = config.contentBuilder()
        }
    }
}

// MARK: - Assorted iOS 16 SwiftUI modifiers

enum CompatToolbarPlacement {
    case navigationBar
    case tabBar
    case bottomBar

    @available(iOS 16.0, *)
    var native: ToolbarPlacement {
        switch self {
        case .navigationBar: return .navigationBar
        case .tabBar: return .tabBar
        case .bottomBar: return .bottomBar
        }
    }
}

enum CompatScrollIndicatorVisibility {
    case visible
    case hidden

    @available(iOS 16.0, *)
    var native: ScrollIndicatorVisibility {
        switch self {
        case .visible: return .visible
        case .hidden: return .hidden
        }
    }
}

enum CompatScrollDismissesKeyboardMode {
    case automatic
    case immediately
    case interactively
    case never

    @available(iOS 16.0, *)
    var native: ScrollDismissesKeyboardMode {
        switch self {
        case .automatic: return .automatic
        case .immediately: return .immediately
        case .interactively: return .interactively
        case .never: return .never
        }
    }
}

extension View {
    @ViewBuilder
    func compatScrollContentBackground(_ visibility: Visibility) -> some View {
        if #available(iOS 16.0, *) {
            self.scrollContentBackground(visibility)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatPersistentSystemOverlays(_ visibility: Visibility) -> some View {
        if #available(iOS 16.0, *) {
            self.persistentSystemOverlays(visibility)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatToolbarBackground<S: ShapeStyle>(_ style: S, for placement: CompatToolbarPlacement) -> some View {
        if #available(iOS 16.0, *) {
            self.toolbarBackground(style, for: placement.native)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatToolbarBackground(_ visibility: Visibility, for placement: CompatToolbarPlacement) -> some View {
        if #available(iOS 16.0, *) {
            self.toolbarBackground(visibility, for: placement.native)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatScrollIndicators(_ visibility: CompatScrollIndicatorVisibility) -> some View {
        if #available(iOS 16.0, *) {
            self.scrollIndicators(visibility.native)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatScrollDismissesKeyboard(_ mode: CompatScrollDismissesKeyboardMode) -> some View {
        if #available(iOS 16.0, *) {
            self.scrollDismissesKeyboard(mode.native)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatAlignmentGuideListRowSeparatorLeading(_ computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View {
        if #available(iOS 16.0, *) {
            self.alignmentGuide(.listRowSeparatorLeading, computeValue: computeValue)
        } else {
            self
        }
    }
}

/// iOS 15 fallback for `UNUserNotificationCenter.setBadgeCount(_:withCompletionHandler:)`.
func compatSetBadgeCount(_ count: Int, completion: ((Error?) -> Void)? = nil) {
    if #available(iOS 16.0, *) {
        UNUserNotificationCenter.current().setBadgeCount(count) { error in completion?(error) }
    } else {
        DispatchQueue.main.async {
            UIApplication.shared.applicationIconBadgeNumber = count
            completion?(nil)
        }
    }
}

// MARK: - ViewThatFits (iOS 16+)

/// iOS 15 fallback for `ViewThatFits`: renders the LAST candidate (the
/// wrapped / compact layout in every call site), which never overflows.
struct CompatViewThatFits<Content: View>: View {
    private let fallback: AnyView

    init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {
        var collected: [AnyView] = []
        CompatViewThatFits.collect(content(), into: &collected)
        self.fallback = collected.last ?? AnyView(EmptyView())
    }

    var body: some View { fallback }

    private static func collect<V: View>(_ view: V, into out: inout [AnyView]) {
        let mirror = Mirror(reflecting: view)
        if mirror.displayStyle == .tuple {
            for child in mirror.children {
                if let nested = child.value as? any View { collect(nested, into: &out) }
            }
            return
        }
        if let value = mirror.children.first(where: { $0.label == "value" })?.value {
            let inner = Mirror(reflecting: value)
            if inner.displayStyle == .tuple {
                for child in inner.children {
                    if let nested = child.value as? any View { collect(nested, into: &out) }
                }
                return
            }
        }
        out.append(AnyView(view))
    }
}

// MARK: - ShareLink (iOS 16+)

/// Drop-in for `ShareLink(item:)`: native on iOS 16+, a button presenting
/// `UIActivityViewController` on iOS 15.
struct CompatShareLink<Label: View>: View {
    enum Payload {
        case url(URL)
        case string(String)
    }
    let payload: Payload
    let label: Label

    init(item: URL, @ViewBuilder label: () -> Label) {
        self.payload = .url(item)
        self.label = label()
    }

    init(item: String, @ViewBuilder label: () -> Label) {
        self.payload = .string(item)
        self.label = label()
    }

    @ViewBuilder
    var body: some View {
        if #available(iOS 16.0, *) {
            switch payload {
            case .url(let url):
                ShareLink(item: url) { label }
            case .string(let text):
                ShareLink(item: text) { label }
            }
        } else {
            Button {
                switch payload {
                case .url(let url): compatPresentShareSheet([url])
                case .string(let text): compatPresentShareSheet([text])
                }
            } label: {
                label
            }
        }
    }
}

extension CompatShareLink where Label == Image {
    init(item: URL) {
        self.init(item: item) { Image(systemName: "square.and.arrow.up") }
    }

    init(item: String) {
        self.init(item: item) { Image(systemName: "square.and.arrow.up") }
    }
}

@MainActor
func compatPresentShareSheet(_ items: [Any]) {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
    guard let window = scene?.windows.first(where: { $0.isKeyWindow }) ?? scene?.windows.first,
          let root = window.rootViewController else { return }
    var top = root
    while let presented = top.presentedViewController { top = presented }
    let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
    if let pop = vc.popoverPresentationController {
        pop.sourceView = top.view
        pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
        pop.permittedArrowDirections = []
    }
    top.present(vc, animated: true)
}

// MARK: - PhotosPicker / PHPicker (PhotosUI, iOS 14+)

/// One picked photo-library item. Backed by `PHPickerResult`'s item provider
/// on every iOS version, so the app never needs `PhotosPickerItem` (iOS 16).
struct CompatPhotosPickerItem: Identifiable, Equatable {
    let id = UUID()
    let itemIdentifier: String?
    let supportedContentTypes: [UTType]
    fileprivate let provider: NSItemProvider

    static func == (lhs: CompatPhotosPickerItem, rhs: CompatPhotosPickerItem) -> Bool {
        lhs.id == rhs.id
    }

    func loadData() async -> Data? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) else { return nil }
        return await withCheckedContinuation { (cont: CheckedContinuation<Data?, Never>) in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                cont.resume(returning: data)
            }
        }
    }

    /// Copies the picked video to a temp file and returns its URL (the
    /// provider's own URL is only valid inside the callback).
    func loadVideoFileURL() async -> URL? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier) else { return nil }
        return await withCheckedContinuation { (cont: CheckedContinuation<URL?, Never>) in
            provider.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { url, _ in
                guard let url = url else { cont.resume(returning: nil); return }
                let tmp = FileManager.default.temporaryDirectory
                    .appendingPathComponent(String(UUID().uuidString.prefix(8)) + "_" + url.lastPathComponent)
                do {
                    try FileManager.default.copyItem(at: url, to: tmp)
                    cont.resume(returning: tmp)
                } catch {
                    cont.resume(returning: nil)
                }
            }
        }
    }
}

private struct CompatPHPickerRepresentable: UIViewControllerRepresentable {
    let filter: PHPickerFilter
    let maxSelectionCount: Int
    let onPicked: ([CompatPhotosPickerItem]) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = filter
        config.selectionLimit = maxSelectionCount
        let vc = PHPickerViewController(configuration: config)
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: CompatPHPickerRepresentable
        init(_ parent: CompatPHPickerRepresentable) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            let items = results.map { result -> CompatPhotosPickerItem in
                CompatPhotosPickerItem(
                    itemIdentifier: result.assetIdentifier,
                    supportedContentTypes: result.itemProvider.registeredTypeIdentifiers.compactMap { UTType($0) },
                    provider: result.itemProvider
                )
            }
            let onPicked = parent.onPicked
            let dismiss = parent.dismiss
            picker.dismiss(animated: true) {
                if !items.isEmpty { onPicked(items) }
                dismiss()
            }
        }
    }
}

extension View {
    func compatPhotoPicker(isPresented: Binding<Bool>,
                           selection: Binding<[CompatPhotosPickerItem]>,
                           maxSelectionCount: Int = 0,
                           matching filter: PHPickerFilter = .images) -> some View {
        self.sheet(isPresented: isPresented) {
            CompatPHPickerRepresentable(filter: filter, maxSelectionCount: maxSelectionCount) { items in
                selection.wrappedValue = items
            }
            .ignoresSafeArea()
        }
    }

    func compatPhotoPicker(isPresented: Binding<Bool>,
                           selection: Binding<CompatPhotosPickerItem?>,
                           matching filter: PHPickerFilter = .images) -> some View {
        self.sheet(isPresented: isPresented) {
            CompatPHPickerRepresentable(filter: filter, maxSelectionCount: 1) { items in
                selection.wrappedValue = items.first
            }
            .ignoresSafeArea()
        }
    }
}

// MARK: - More iOS 16 modifier backports

extension View {
    /// `.contextMenu { menu } preview: { preview }` (iOS 16+) with a
    /// system-default preview on iOS 15.
    @ViewBuilder
    func compatContextMenuWithPreview<M: View, P: View>(@ViewBuilder menuItems: () -> M,
                                                        @ViewBuilder preview: () -> P) -> some View {
        if #available(iOS 16.0, *) {
            self.contextMenu(menuItems: menuItems, preview: preview)
        } else {
            self.contextMenu(menuItems: menuItems)
        }
    }

    @ViewBuilder
    func compatDraggable(_ item: String) -> some View {
        if #available(iOS 16.0, *) {
            self.draggable(item)
        } else {
            self.onDrag { NSItemProvider(object: item as NSString) }
        }
    }

    @ViewBuilder
    func compatLineLimit(_ range: ClosedRange<Int>) -> some View {
        if #available(iOS 16.0, *) {
            self.lineLimit(range)
        } else {
            self.lineLimit(range.upperBound)
        }
    }

    @ViewBuilder
    func compatFontWeight(_ weight: Font.Weight) -> some View {
        if #available(iOS 16.0, *) {
            self.fontWeight(weight)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatBold() -> some View {
        if #available(iOS 16.0, *) {
            self.bold()
        } else {
            self
        }
    }

    @ViewBuilder
    func compatToolbar(_ visibility: Visibility, for placement: CompatToolbarPlacement) -> some View {
        if #available(iOS 16.0, *) {
            self.toolbar(visibility, for: placement.native)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatMenuStyleButton() -> some View {
        if #available(iOS 16.0, *) {
            self.menuStyle(.button)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatNavigationSplitViewColumnWidth(_ width: CGFloat) -> some View {
        if #available(iOS 16.0, *) {
            self.navigationSplitViewColumnWidth(width)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatAccessibilityActions<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        if #available(iOS 16.0, *) {
            self.accessibilityActions(content)
        } else {
            self
        }
    }

    /// Drives an `[String]`-backed `CompatPathNavigationStack` row: pushes the
    /// value on iOS 16+, pushes a plain destination link on iOS 15.
    @ViewBuilder
    func compatValueNavigationLink<D: View, L: View>(value: String,
                                                     @ViewBuilder destination: () -> D,
                                                     @ViewBuilder label: () -> L) -> some View {
        if #available(iOS 16.0, *) {
            NavigationLink(value: value, label: label)
        } else {
            NavigationLink(destination: destination(), label: label)
        }
    }
}

/// `UITextView(usingTextLayoutManager: true)` (iOS 16+) with a TextKit 1
/// fallback on iOS 15.
func compatMakeTextView() -> UITextView {
    if #available(iOS 16.0, *) {
        return UITextView(usingTextLayoutManager: true)
    }
    return UITextView()
}

/// True when `tv` lays out with TextKit 1 (the legacy `layoutManager` path).
func compatTextViewUsesTextKit1(_ tv: UITextView) -> Bool {
    if #available(iOS 16.0, *) {
        return tv.textLayoutManager == nil
    }
    return true
}

// MARK: - TextField(axis:) (iOS 16+)

/// Multi-line `TextField(_:text:axis:)` is iOS 16+. On iOS 15 this falls back
/// to a single-line `TextField` (the text still edits normally).
@ViewBuilder
@_disfavoredOverload
func compatTextField<S: StringProtocol>(_ title: S, text: Binding<String>, axis: Axis) -> some View {
    if #available(iOS 16.0, *) {
        TextField(title, text: text, axis: axis)
    } else {
        TextField(title, text: text)
    }
}

@ViewBuilder
func compatTextField(_ title: LocalizedStringKey, text: Binding<String>, axis: Axis) -> some View {
    if #available(iOS 16.0, *) {
        TextField(title, text: text, axis: axis)
    } else {
        TextField(title, text: text)
    }
}
