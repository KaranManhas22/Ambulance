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
            Capsule()
                .fill(Color.secondary.opacity(0.2))
                .frame(width: 42, height: 5)
                .padding(.top, 12)
                .padding(.bottom, 15)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 17) {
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
                                .frame(minHeight: 32)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(AppTheme.accent)
                    }
                }
                .padding(.horizontal, 22)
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
                    Text(isChoosingOnMap ? "Use this destination" : "Choose ambulance")
                    Image(systemName: "arrow.right")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 54)
                .background(AppTheme.primaryGradient, in: RoundedRectangle(cornerRadius: 18))
                .opacity(canContinue ? 1 : 0.45)
            }
            .buttonStyle(.plain)
            .disabled(!canContinue)
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 12)
        }
        .background(Color.appSystemBackground)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30))
        .shadow(color: .black.opacity(0.09), radius: 18, y: -5)
        .onChange(of: isFocused) { _, value in onFocusChanged(value) }
        .onChange(of: selectedDestination) { _, destination in
            if destination != nil { isFocused = false }
        }
    }

    private var canContinue: Bool {
        !isResolving && (isChoosingOnMap ? !query.isEmpty && query != "Locating..." : selectedDestination != nil)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: isChoosingOnMap ? "mappin.and.ellipse" : "location.north.fill")
                .font(.title3.weight(.bold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 44, height: 44)
                .background(AppTheme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 15))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(isChoosingOnMap ? "Place your destination" : "Where do you need help?")
                    .font(.title3.weight(.bold))
                Text(isChoosingOnMap ? "Move the map beneath the pin" : "Choose a hospital or destination")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private var routeFields: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                locationIcon("location.fill", color: .blue)
                VStack(alignment: .leading, spacing: 4) {
                    Text("PICKUP LOCATION").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    Text(pickupTitle).font(.subheadline.weight(.semibold)).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            Divider().padding(.leading, 60)
            HStack(spacing: 12) {
                locationIcon("building.2.crop.circle.fill", color: AppTheme.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("DESTINATION").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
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
        .background(Color.appSecondarySystemBackground.opacity(0.7), in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.primary.opacity(0.06)))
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
            .background(color.opacity(0.1), in: Circle())
            .accessibilityHidden(true)
    }
}
