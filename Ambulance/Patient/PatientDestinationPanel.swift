import SwiftUI
import MapKit

struct PatientDestinationPanel: View {
    let query: String
    let pickupTitle: String
    let selectedDestination: String?
    let isChoosingOnMap: Bool
    let isResolving: Bool
    let locationMessage: String?
    let locationDenied: Bool
    let routeSummary: String?
    let searchMessage: String?
    let completions: [MKLocalSearchCompletion]
    let onQueryChanged: (String) -> Void
    let onSelect: (MKLocalSearchCompletion) -> Void
    let onFocusChanged: (Bool) -> Void
    let onChooseMap: () -> Void
    let onConfirm: () -> Void
    let onContinue: () -> Void
    let onLocationHelp: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    routeFields

                    if let locationMessage {
                        Button(action: onLocationHelp) {
                            Label(locationMessage, systemImage: locationDenied ? "location.slash" : "location.circle")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(AppTheme.accent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(AppTheme.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }

                    if !completions.isEmpty && selectedDestination == nil && !isChoosingOnMap {
                        searchResults
                    } else if let searchMessage {
                        Label(searchMessage, systemImage: "magnifyingglass")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !isChoosingOnMap {
                        Button {
                            isFocused = false
                            onChooseMap()
                        } label: {
                            Label("Choose destination on map", systemImage: "mappin.and.ellipse")
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 24)
                .padding(.bottom, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)

            Button {
                isFocused = false
                if isChoosingOnMap { onConfirm() } else { onContinue() }
            } label: {
                HStack(spacing: 10) {
                    if isResolving { ProgressView().tint(.white) }
                    Text(isChoosingOnMap ? "Confirm destination" : "Continue to ambulance")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 18)
                .frame(minHeight: 54)
                .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: 14))
                .opacity(canContinue ? 1 : 0.45)
            }
            .buttonStyle(.plain)
            .disabled(!canContinue)
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24)
                .fill(AppTheme.surface)
                .ignoresSafeArea(edges: .bottom)
        }
        .shadow(color: .black.opacity(0.06), radius: 16, y: -4)
        .onChange(of: isFocused) { _, value in onFocusChanged(value) }
        .onChange(of: selectedDestination) { _, destination in
            if destination != nil { isFocused = false }
        }
    }

    private var canContinue: Bool {
        !isResolving && (isChoosingOnMap ? !query.isEmpty && query != "Locating..." : selectedDestination != nil)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(isChoosingOnMap ? "Set your destination" : "Arrange your ambulance")
                .font(.title2.weight(.semibold))
                .tracking(-0.5)
            Text(isChoosingOnMap ? "Move the map to position the pin." : "Start with your pickup and destination.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var routeFields: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                locationIcon("circle.inset.filled", color: .secondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pickup location").font(.caption).foregroundStyle(.secondary)
                    Text(pickupTitle).font(.subheadline.weight(.semibold)).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            Divider().padding(.leading, 60)
            HStack(spacing: 12) {
                locationIcon("mappin", color: AppTheme.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Destination").font(.caption).foregroundStyle(.secondary)
                    TextField("Search a hospital or address", text: Binding(get: { query }, set: onQueryChanged))
                        .font(.subheadline.weight(.semibold))
                        .focused($isFocused)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .accessibilityLabel("Search destination")
                    if let routeSummary, selectedDestination != nil {
                        Text(routeSummary).font(.caption).foregroundStyle(.secondary)
                    }
                }
                if !query.isEmpty {
                    Button {
                        onQueryChanged("")
                        isFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            .frame(width: 36, height: 44)
                    }
                    .accessibilityLabel("Clear destination")
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .padding(.vertical, 12)
        }
        .background(AppTheme.inset.opacity(0.65), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppTheme.border))
    }

    private var searchResults: some View {
        VStack(spacing: 0) {
            ForEach(completions, id: \.self) { completion in
                Button {
                    isFocused = false
                    onSelect(completion)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "mappin.circle.fill").foregroundStyle(AppTheme.accent)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(completion.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                            Text(completion.subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "arrow.up.left").font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
    }

    private func locationIcon(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 34, height: 34)
            .accessibilityHidden(true)
    }
}
