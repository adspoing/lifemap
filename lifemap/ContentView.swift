//
//  ContentView.swift
//  lifemap
//
//  Created by 胡春望 on 22/3/26.
//

import SwiftUI
import UIKit
import MapKit
import CoreLocation
import Combine
import Photos

private enum CountryStatus: String, CaseIterable, Identifiable {
    case visited
    case worked
    case lived

    var id: String { rawValue }

    var title: String {
        switch self {
        case .visited:
            return "Visited"
        case .worked:
            return "Worked"
        case .lived:
            return "Lived"
        }
    }

    var icon: String {
        switch self {
        case .visited:
            return "airplane"
        case .worked:
            return "briefcase.fill"
        case .lived:
            return "house.fill"
        }
    }

    var color: Color {
        switch self {
        case .visited:
            return Color(red: 0.40, green: 0.72, blue: 1.00)
        case .worked:
            return Color(red: 0.23, green: 0.46, blue: 0.96)
        case .lived:
            return Color(red: 0.29, green: 0.83, blue: 0.62)
        }
    }

    var uiColor: UIColor {
        switch self {
        case .visited:
            return UIColor(red: 0.40, green: 0.72, blue: 1.00, alpha: 1)
        case .worked:
            return UIColor(red: 0.23, green: 0.46, blue: 0.96, alpha: 1)
        case .lived:
            return UIColor(red: 0.29, green: 0.83, blue: 0.62, alpha: 1)
        }
    }
}

private enum ShareTheme: String, CaseIterable, Identifiable {
    case minimal
    case dark
    case story

    var id: String { rawValue }

    var title: String {
        switch self {
        case .minimal:
            return "Minimal"
        case .dark:
            return "Dark"
        case .story:
            return "Story"
        }
    }
}

private enum WorldRegion: String, CaseIterable, Identifiable {
    case asia = "Asia"
    case europe = "Europe"
    case africa = "Africa"
    case americas = "Americas"
    case oceania = "Oceania"

    var id: String { rawValue }

    var tint: Color {
        switch self {
        case .asia:
            return Color(red: 0.96, green: 0.66, blue: 0.25)
        case .europe:
            return Color(red: 0.40, green: 0.72, blue: 1.00)
        case .africa:
            return Color(red: 0.29, green: 0.83, blue: 0.62)
        case .americas:
            return Color(red: 0.95, green: 0.43, blue: 0.43)
        case .oceania:
            return Color(red: 0.72, green: 0.56, blue: 0.97)
        }
    }
}

private enum HomeListFilter: Identifiable {
    case places
    case worked
    case lived

    var id: String {
        switch self {
        case .places:
            return "places"
        case .worked:
            return "worked"
        case .lived:
            return "lived"
        }
    }

    var title: String {
        switch self {
        case .places:
            return "Mapped Places"
        case .worked:
            return "Worked Places"
        case .lived:
            return "Lived Places"
        }
    }
}

private struct RegionDisplayMetadata {
    let title: String
    let searchAliases: [String]
    let flag: String?
}

private enum RegionDisplayPolicy {
    private static let sensitiveOverrides: [String: RegionDisplayMetadata] = [
        "TWN": RegionDisplayMetadata(
            title: "Taiwan",
            searchAliases: ["Taiwan", "Taiwan Region", "Chinese Taipei", "台灣", "台湾"],
            flag: "🇹🇼"
        ),
        "PSE": RegionDisplayMetadata(
            title: "Palestine",
            searchAliases: ["Palestine", "Palestinian Territories", "巴勒斯坦"],
            flag: "🇵🇸"
        ),
        "HKG": RegionDisplayMetadata(
            title: "Hong Kong",
            searchAliases: ["Hong Kong", "Hong Kong SAR", "香港"],
            flag: "🇭🇰"
        ),
        "MAC": RegionDisplayMetadata(
            title: "Macao",
            searchAliases: ["Macao", "Macau", "Macao SAR", "澳门", "澳門"],
            flag: "🇲🇴"
        )
    ]

    static func metadata(for country: CountryRecord) -> RegionDisplayMetadata {
        sensitiveOverrides[country.iso3] ?? RegionDisplayMetadata(
            title: country.name,
            searchAliases: [country.name, country.iso3],
            flag: country.flag
        )
    }
}

private struct CountryRecord: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let flag: String
    let iso3: String
    let latitude: CLLocationDegrees
    let longitude: CLLocationDegrees
    var status: CountryStatus?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var normalizedX: CGFloat {
        CGFloat((longitude + 180) / 360)
    }

    var normalizedY: CGFloat {
        CGFloat((90 - latitude) / 180)
    }

    var region: WorldRegion {
        RegionClassifier.region(for: self)
    }

    var displayMetadata: RegionDisplayMetadata {
        RegionDisplayPolicy.metadata(for: self)
    }

    var displayName: String {
        displayMetadata.title
    }

    var displayFlag: String? {
        displayMetadata.flag
    }

    var searchableTerms: [String] {
        displayMetadata.searchAliases
    }
}

private enum CountryStatusStore {
    private static let defaultsKey = "lifemap.saved-country-statuses"

    static func loadStatuses() -> [String: CountryStatus] {
        guard let saved = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: String] else {
            return CountryRecord.seededStatuses
        }

        let decoded = saved.reduce(into: [String: CountryStatus]()) { partialResult, entry in
            guard let status = CountryStatus(rawValue: entry.value) else { return }
            partialResult[entry.key] = status
        }

        return decoded.isEmpty ? CountryRecord.seededStatuses : decoded
    }

    static func save(countries: [CountryRecord]) {
        let encoded = countries.reduce(into: [String: String]()) { partialResult, country in
            guard let status = country.status else { return }
            partialResult[country.iso3] = status.rawValue
        }
        UserDefaults.standard.set(encoded, forKey: defaultsKey)
    }
}

private enum RegionClassifier {
    private static let overrides: [String: WorldRegion] = [
        "RUS": .europe,
        "TUR": .asia,
        "EGY": .africa,
        "KAZ": .asia,
        "GEO": .asia,
        "ARM": .asia,
        "AZE": .asia,
        "PAN": .americas,
        "ISL": .europe,
        "GRL": .americas,
        "IDN": .asia,
        "PNG": .oceania,
        "NZL": .oceania,
        "AUS": .oceania,
        "JPN": .asia,
        "PHL": .asia,
        "CYP": .europe
    ]

    static func region(for country: CountryRecord) -> WorldRegion {
        if let override = overrides[country.iso3] {
            return override
        }

        let latitude = country.latitude
        let longitude = country.longitude

        if latitude < -10, longitude >= 110 {
            return .oceania
        }

        if longitude <= -25 {
            return .americas
        }

        if latitude < 37, longitude > -20, longitude < 60 {
            return .africa
        }

        if longitude >= -25, longitude <= 60, latitude >= 35 {
            return .europe
        }

        if longitude >= 60 {
            return .asia
        }

        if longitude >= 110 {
            return .oceania
        }

        return .africa
    }
}

private struct CountryBoundary {
    let name: String
    let iso3: String?
    let iso2: String?
    let polygons: [[CLLocationCoordinate2D]]
}

private struct BoundaryFeatureCollection: Decodable {
    let features: [BoundaryFeature]
}

private struct BoundaryFeature: Decodable {
    let properties: BoundaryProperties
    let geometry: BoundaryGeometry
}

private struct BoundaryProperties: Decodable {
    let name: String
    let iso3: String
    let iso2: String

    enum CodingKeys: String, CodingKey {
        case name
        case iso3 = "ISO3166-1-Alpha-3"
        case iso2 = "ISO3166-1-Alpha-2"
    }
}

private enum BoundaryGeometry: Decodable {
    case polygon([[[Double]]])
    case multiPolygon([[[[Double]]]])

    enum CodingKeys: CodingKey {
        case type
        case coordinates
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "Polygon":
            self = .polygon(try container.decode([[[Double]]].self, forKey: .coordinates))
        case "MultiPolygon":
            self = .multiPolygon(try container.decode([[[[Double]]]].self, forKey: .coordinates))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .type,
                in: container,
                debugDescription: "Unsupported geometry type: \(type)"
            )
        }
    }
}

private enum CountryBoundaryStore {
    static let allBoundaries = loadBoundaries()
    static let boundariesByName: [String: CountryBoundary] = allBoundaries.reduce(into: [:]) { partialResult, item in
        partialResult[item.name] = item
    }
    static let boundariesByISO3: [String: CountryBoundary] = allBoundaries.reduce(into: [:]) { partialResult, item in
        if let iso3 = item.iso3, iso3 != "-99" {
            partialResult[iso3] = item
        }
    }

    private static func loadBoundaries() -> [CountryBoundary] {
        guard let url = Bundle.main.url(forResource: "countries", withExtension: "geojson"),
              let data = try? Data(contentsOf: url),
              let collection = try? JSONDecoder().decode(BoundaryFeatureCollection.self, from: data) else {
            return []
        }

        func convertRing(_ ring: [[Double]]) -> [CLLocationCoordinate2D] {
            ring.map { pair in
                CLLocationCoordinate2D(latitude: pair[1], longitude: pair[0])
            }
        }

        return collection.features.map { feature in
            let polygons: [[CLLocationCoordinate2D]]
            switch feature.geometry {
            case .polygon(let coordinates):
                polygons = coordinates.map(convertRing)
            case .multiPolygon(let coordinates):
                polygons = coordinates.flatMap { $0.map(convertRing) }
            }

            return CountryBoundary(
                name: feature.properties.name,
                iso3: feature.properties.iso3,
                iso2: feature.properties.iso2,
                polygons: polygons
            )
        }
    }

    static func boundary(for country: CountryRecord) -> CountryBoundary? {
        boundariesByISO3[country.iso3] ?? boundariesByName[country.name]
    }

    static func mapRect(for country: CountryRecord) -> MKMapRect? {
        guard let boundary = boundary(for: country) else { return nil }

        var rect: MKMapRect?
        for polygon in boundary.polygons {
            for coordinate in polygon {
                let point = MKMapPoint(coordinate)
                let pointRect = MKMapRect(origin: point, size: MKMapSize(width: 0, height: 0))
                rect = rect.map { $0.union(pointRect) } ?? pointRect
            }
        }

        guard let rect, !rect.isNull else { return nil }

        let padded = rect.insetBy(dx: -rect.size.width * 0.18, dy: -rect.size.height * 0.18)
        let minimumSize = MKMapSize(width: 450_000, height: 450_000)
        let width = max(padded.size.width, minimumSize.width)
        let height = max(padded.size.height, minimumSize.height)

        return MKMapRect(
            x: padded.midX - width / 2,
            y: padded.midY - height / 2,
            width: width,
            height: height
        )
    }

    static func allCountries(statuses: [String: CountryStatus]) -> [CountryRecord] {
        allBoundaries
            .compactMap { boundary in
                guard let iso3 = boundary.iso3, iso3 != "-99" else { return nil }
                let centroid = centroid(for: boundary.polygons)
                return CountryRecord(
                    name: boundary.name,
                    flag: flagEmoji(from: boundary.iso2),
                    iso3: iso3,
                    latitude: centroid.latitude,
                    longitude: centroid.longitude,
                    status: statuses[iso3]
                )
            }
            .sorted { $0.name < $1.name }
    }

    private static func centroid(for polygons: [[CLLocationCoordinate2D]]) -> CLLocationCoordinate2D {
        let points = polygons.flatMap { $0 }
        guard !points.isEmpty else {
            return CLLocationCoordinate2D(latitude: 0, longitude: 0)
        }

        let lat = points.map(\.latitude).reduce(0, +) / Double(points.count)
        let lon = points.map(\.longitude).reduce(0, +) / Double(points.count)
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private static func flagEmoji(from iso2: String?) -> String {
        guard let iso2, iso2.count == 2, iso2 != "-99" else { return "🏳️" }
        let base: UInt32 = 127397
        return iso2.uppercased().unicodeScalars.compactMap {
            UnicodeScalar(base + $0.value)
        }.map(String.init).joined()
    }
}

struct ContentView: View {
    @State private var countries = CountryRecord.persistedData
    @State private var showingAddCountry = false
    @State private var showingShare = false
    @State private var selectedPlace: CountryRecord?
    @State private var activeHomeFilter: HomeListFilter?
    @StateObject private var locationStore = CurrentLocationStore()

    var body: some View {
        NavigationStack {
            ZStack {
                AppPalette.background
                    .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        header
                        homeMapCard
                        RegionalProgressCard(countries: $countries)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                }
            }
            .navigationBarHidden(true)
            .task {
                locationStore.requestLocation()
            }
            .sheet(isPresented: $showingAddCountry) {
                AddCountryView(countries: $countries)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingShare) {
                ShareMapView(countries: countries)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $activeHomeFilter) { filter in
                PlaceListSheet(
                    countries: $countries,
                    title: filter.title,
                    countriesToShow: filteredCountries(for: filter)
                )
            }
            .navigationDestination(item: $selectedPlace) { place in
                PlaceDetailView(countries: $countries, countryID: place.id)
            }
            .onChange(of: countries) { _, newValue in
                CountryStatusStore.save(countries: newValue)
            }
        }
    }

    private var visitedCountries: [CountryRecord] {
        countries.filter { $0.status != nil }
    }

    private var livedCount: Int {
        countries.filter { $0.status == .lived }.count
    }

    private var workedCount: Int {
        countries.filter { $0.status == .worked }.count
    }

    private var visitedCount: Int {
        visitedCountries.count
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text("LifeMap")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("Map-first travel journal for places you've explored, worked, and called home.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppPalette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppPalette.accent, AppPalette.highlight],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "globe.americas.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 54, height: 54)
            .shadow(color: AppPalette.accent.opacity(0.4), radius: 20, y: 8)
        }
    }

    private var homeMapCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Your World")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("Swipe to explore nearby")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppPalette.secondaryText)
                }

                Text(locationStore.placeLabel)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppPalette.highlight)

                Text("Map labels and boundaries are for travel logging only and do not represent a political position.")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppPalette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            WorldMapView(
                countries: countries,
                selectedCountry: nil,
                showsHint: true,
                allowsPan: true,
                allowsZoom: true,
                allowsSelection: true,
                focusCoordinate: locationStore.coordinate,
                focusSpan: MKCoordinateSpan(latitudeDelta: 14, longitudeDelta: 14),
                onSelect: { country in
                    selectedPlace = country
                }
            )
                .frame(height: 330)

            statsSection
            actionButtons
        }
        .padding(20)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }

    private var statsSection: some View {
        HStack(spacing: 14) {
            Button {
                activeHomeFilter = .places
            } label: {
                StatCard(title: "Places", value: "\(visitedCount)", icon: "globe.europe.africa.fill", tint: AppPalette.accent)
            }
            .buttonStyle(.plain)

            Button {
                activeHomeFilter = .worked
            } label: {
                StatCard(title: "Worked", value: "\(workedCount)", icon: "briefcase.fill", tint: CountryStatus.worked.color)
            }
            .buttonStyle(.plain)

            Button {
                activeHomeFilter = .lived
            } label: {
                StatCard(title: "Lived", value: "\(livedCount)", icon: "house.fill", tint: CountryStatus.lived.color)
            }
            .buttonStyle(.plain)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                showingShare = true
            } label: {
                Label("Share Map", systemImage: "square.and.arrow.up.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        LinearGradient(
                            colors: [AppPalette.accent, AppPalette.highlight],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: AppPalette.accent.opacity(0.35), radius: 16, y: 12)
            }

            Button {
                showingAddCountry = true
            } label: {
                Label("Add Place", systemImage: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(AppPalette.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    private func filteredCountries(for filter: HomeListFilter) -> [CountryRecord] {
        switch filter {
        case .places:
            return countries.filter { $0.status != nil }.sorted { $0.displayName < $1.displayName }
        case .worked:
            return countries.filter { $0.status == .worked }.sorted { $0.displayName < $1.displayName }
        case .lived:
            return countries.filter { $0.status == .lived }.sorted { $0.displayName < $1.displayName }
        }
    }
}

private struct AddCountryView: View {
    @Binding var countries: [CountryRecord]
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var selectedCountryID: CountryRecord.ID?
    @State private var selectedStatus: CountryStatus = .visited
    @FocusState private var isSearchFieldFocused: Bool

    private let defaultVisibleLimit = 80

    private var listHeight: CGFloat {
        searchText.isEmpty ? 380 : 520
    }

    private var filteredCountries: [CountryRecord] {
        if searchText.isEmpty {
            return countries
        }

        return countries.filter {
            $0.searchableTerms.contains { $0.localizedCaseInsensitiveContains(searchText) }
        }
    }

    private var visibleCountries: [CountryRecord] {
        if searchText.isEmpty {
            let prioritized = countries.sorted { lhs, rhs in
                switch (lhs.status != nil, rhs.status != nil) {
                case (true, false):
                    return true
                case (false, true):
                    return false
                default:
                    return lhs.displayName < rhs.displayName
                }
            }
            return Array(prioritized.prefix(defaultVisibleLimit))
        }

        return filteredCountries
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppPalette.background
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 18) {
                    searchField

                    countryListCard

                    if let selectedCountry = selectedCountry {
                        editorCard(for: selectedCountry)
                    } else {
                        emptySelectionCard
                    }
                }
                .padding(20)
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundStyle(.white)
                }
                ToolbarItem(placement: .principal) {
                    Text("Add Place")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
    }

    private var selectedCountry: CountryRecord? {
        countries.first(where: { $0.id == selectedCountryID })
    }

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppPalette.secondaryText)
            TextField("Search place or region", text: $searchText)
                .textInputAutocapitalization(.words)
                .foregroundStyle(.white)
                .focused($isSearchFieldFocused)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }

    private var countryListCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Places & Regions")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)

                Spacer()

                Text("\(filteredCountries.count) results")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppPalette.secondaryText)
            }

            if searchText.isEmpty && filteredCountries.count > visibleCountries.count {
                Text("Showing the first \(visibleCountries.count) places for speed. Search to narrow the full list.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppPalette.secondaryText)
            }

            ScrollView(showsIndicators: true) {
                LazyVStack(spacing: 10) {
                    ForEach(visibleCountries) { country in
                        Button {
                            selectedCountryID = country.id
                            selectedStatus = country.status ?? .visited
                            isSearchFieldFocused = false
                        } label: {
                            HStack(spacing: 12) {
                                if let flag = country.displayFlag {
                                    Text(flag)
                                        .font(.system(size: 24))
                                } else {
                                    Image(systemName: "mappin.circle.fill")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(AppPalette.highlight)
                                        .frame(width: 24)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(country.displayName)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white)

                                    if let status = country.status {
                                        Label(status.title, systemImage: status.icon)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(status.color)
                                    } else {
                                        Text("Not added yet")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(AppPalette.secondaryText)
                                    }
                                }

                                Spacer()

                                Image(systemName: selectedCountryID == country.id ? "checkmark.circle.fill" : "chevron.right")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(selectedCountryID == country.id ? AppPalette.highlight : AppPalette.secondaryText)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 14)
                            .background(AppPalette.card.opacity(selectedCountryID == country.id ? 1 : 0.76))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: listHeight)
        }
        .padding(18)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }

    private func editorCard(for country: CountryRecord) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                HStack(spacing: 8) {
                    Text(country.displayName)
                    if let flag = country.displayFlag {
                        Text(flag)
                    }
                }
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                if let status = country.status {
                    Text(status.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(status.color)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(status.color.opacity(0.15))
                        .clipShape(Capsule())
                }
            }

            ForEach(CountryStatus.allCases) { status in
                Button {
                    selectedStatus = status
                } label: {
                    HStack {
                        Image(systemName: selectedStatus == status ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(status.color)
                        Label(status.title, systemImage: status.icon)
                            .foregroundStyle(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(AppPalette.card.opacity(selectedStatus == status ? 1 : 0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Button {
                saveSelection()
            } label: {
                Text("Save")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [AppPalette.accent, AppPalette.highlight],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .padding(20)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }

    private var emptySelectionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Choose a place or region")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text("Search and select a place or region from the list above to begin the two-step flow.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppPalette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }

    private func saveSelection() {
        guard let selectedCountryID else { return }

        if let index = countries.firstIndex(where: { $0.id == selectedCountryID }) {
            countries[index].status = selectedStatus
        }

        dismiss()
    }
}

private struct PlaceDetailView: View {
    @Binding var countries: [CountryRecord]
    let countryID: CountryRecord.ID
    @State private var focusedCountryID: CountryRecord.ID
    @State private var draftStatus: CountryStatus?

    init(countries: Binding<[CountryRecord]>, countryID: CountryRecord.ID) {
        _countries = countries
        self.countryID = countryID
        _focusedCountryID = State(initialValue: countryID)
        let currentCountry = countries.wrappedValue.first(where: { $0.id == countryID })
        _draftStatus = State(initialValue: currentCountry?.status)
    }

    private var country: CountryRecord? {
        countries.first(where: { $0.id == focusedCountryID })
    }

    private var nearbyRegionCount: Int {
        guard let country else { return 0 }
        return countries.filter { $0.region == country.region && $0.status != nil }.count
    }

    private var hasUnsavedStatusChanges: Bool {
        guard let country else { return false }
        return country.status != draftStatus
    }

    var body: some View {
        Group {
            if let country {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        ZStack(alignment: .bottomLeading) {
                            WorldMapView(
                                countries: countries,
                                selectedCountry: country.id,
                                showsHint: false,
                                allowsPan: true,
                                allowsZoom: true,
                                allowsSelection: true,
                                focusRect: CountryBoundaryStore.mapRect(for: country),
                                onSelect: { selectedCountry in
                                    focusedCountryID = selectedCountry.id
                                }
                            )
                            .frame(height: 560)
                            .clipShape(RoundedRectangle(cornerRadius: 0, style: .continuous))
                            .overlay(alignment: .bottom) {
                                LinearGradient(
                                    colors: [Color.clear, Color.black.opacity(0.34)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: 180)
                                .allowsHitTesting(false)
                            }

                            detailHeader(for: country)
                                .padding(.horizontal, 20)
                                .offset(y: 28)
                        }

                        VStack(alignment: .leading, spacing: 18) {
                            statusPanel(for: country)
                            insightsPanel(for: country)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 34)
                    }
                    .padding(.bottom, 20)
                }
                .background(AppPalette.background.ignoresSafeArea())
                .navigationTitle(country.displayName)
                .navigationBarTitleDisplayMode(.inline)
                .onChange(of: focusedCountryID) { _, newValue in
                    draftStatus = countries.first(where: { $0.id == newValue })?.status
                }
            } else {
                Color.clear
                    .background(AppPalette.background.ignoresSafeArea())
            }
        }
    }

    private func detailHeader(for country: CountryRecord) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Place Focus")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppPalette.highlight)

                    HStack(spacing: 10) {
                        Text(country.displayName)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        if let flag = country.displayFlag {
                            Text(flag)
                                .font(.system(size: 24))
                        }
                    }

                    Text("Tap the map to switch focus.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppPalette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                if let status = country.status {
                    Text(status.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(status.color)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(status.color.opacity(0.15))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.card.opacity(0.90))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 20, y: 12)
    }

    private func statusPanel(for country: CountryRecord) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your Status")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

            Text(draftStatus?.title ?? "Not added yet")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(draftStatus?.color ?? AppPalette.secondaryText)

            ForEach(CountryStatus.allCases) { status in
                Button {
                    draftStatus = status
                } label: {
                    HStack {
                        Label(status.title, systemImage: status.icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)

                        Spacer()

                        Image(systemName: draftStatus == status ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(draftStatus == status ? status.color : AppPalette.secondaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(AppPalette.card.opacity(draftStatus == status ? 1 : 0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Button {
                saveStatus(for: country.id)
            } label: {
                Text("Save Status")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(hasUnsavedStatusChanges ? .black : AppPalette.secondaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        Group {
                            if hasUnsavedStatusChanges {
                                LinearGradient(
                                    colors: [AppPalette.highlight, Color(red: 0.85, green: 0.97, blue: 0.72)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            } else {
                                AppPalette.card.opacity(0.76)
                            }
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(hasUnsavedStatusChanges ? Color.clear : AppPalette.cardBorder, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!hasUnsavedStatusChanges)
            .opacity(hasUnsavedStatusChanges ? 1 : 0.9)

            if draftStatus != nil {
                Button(role: .destructive) {
                    draftStatus = nil
                } label: {
                    Text("Remove from map")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(red: 0.95, green: 0.43, blue: 0.43))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppPalette.card.opacity(0.76))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Color(red: 0.95, green: 0.43, blue: 0.43).opacity(0.25), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }

    private func insightsPanel(for country: CountryRecord) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Quick Insights")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

            HStack(spacing: 12) {
                StatCard(title: "Region", value: country.region.rawValue, icon: "square.stack.3d.up.fill", tint: country.region.tint)
                StatCard(title: "Nearby Mapped", value: "\(nearbyRegionCount)", icon: "globe.asia.australia.fill", tint: AppPalette.highlight)
            }

            Text("Map labels and boundaries are for travel logging only and do not represent a political position.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppPalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func saveStatus(for id: CountryRecord.ID) {
        guard let index = countries.firstIndex(where: { $0.id == id }) else { return }
        countries[index].status = draftStatus
    }
}

private struct PlaceListSheet: View {
    @Binding var countries: [CountryRecord]
    let title: String
    let countriesToShow: [CountryRecord]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppPalette.background
                    .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        if countriesToShow.isEmpty {
                            Text("Nothing here yet.")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(AppPalette.secondaryText)
                                .padding(18)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(AppPalette.card)
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        } else {
                            ForEach(countriesToShow) { country in
                                PlaceListRow(country: country) {
                                    removeCountry(country.id)
                                }
                            }
                        }
                    }
                    .padding(20)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundStyle(.white)
                }
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
    }

    private func removeCountry(_ id: CountryRecord.ID) {
        guard let index = countries.firstIndex(where: { $0.id == id }) else { return }
        countries[index].status = nil
    }
}

private struct PlaceListRow: View {
    let country: CountryRecord
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let flag = country.displayFlag {
                Text(flag)
                    .font(.system(size: 26))
            } else {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppPalette.highlight)
                    .frame(width: 28)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(country.displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)

                if let status = country.status {
                    Label(status.title, systemImage: status.icon)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(status.color)
                }
            }

            Spacer()

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(red: 0.95, green: 0.43, blue: 0.43))
                    .padding(10)
                    .background(Color.white.opacity(0.04))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(AppPalette.card.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }
}

private struct ShareMapView: View {
    let countries: [CountryRecord]
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTheme: ShareTheme = .minimal
    @State private var caption = ""
    @State private var isRenderingShareAsset = false
    @State private var isSavingToPhotos = false
    @State private var renderedShareURL: URL?
    @State private var renderedPreviewImage: UIImage?
    @State private var alertMessage = ""
    @State private var showingAlert = false

    private let exportCanvasSize = CGSize(width: 390, height: 844)

    private var visitedCount: Int {
        countries.filter { $0.status != nil }.count
    }

    private var suggestedCaptions: [String] {
        [
            "A visual diary of the places that shaped me.",
            "Still a lot of the map left. That is the fun part.",
            "Visited, worked, lived. A map of chapters, not just trips."
        ]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppPalette.background
                    .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        headerSection
                        themePicker
                        captionSection
                        actionRow
                        generatedPreviewSection
                    }
                    .padding(20)
                }

                if isRenderingShareAsset || isSavingToPhotos {
                    loadingOverlay
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundStyle(.white)
                }
                ToolbarItem(placement: .principal) {
                    Text("Share Your Map")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .alert("Share Preview", isPresented: $showingAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
            .onAppear {
                if caption.isEmpty {
                    caption = defaultCaption
                }
            }
        }
    }

    private var defaultCaption: String {
        "I've explored \(visitedCount) places."
    }

    private var effectiveCaption: String {
        caption.isEmpty ? defaultCaption : caption
    }

    private var exportCacheKey: String {
        "\(selectedTheme.rawValue)|\(effectiveCaption)|\(visitedCount)"
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Share Poster")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppPalette.highlight)

            Text("Generate a clean vertical share card.")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text("Pick a template, add a caption, then generate the final poster before downloading or sharing.")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppPalette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var themePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Template")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)

            HStack(spacing: 10) {
                ForEach(ShareTheme.allCases) { theme in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                            selectedTheme = theme
                        }
                    } label: {
                        HStack {
                            Text(theme.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))

                            Spacer()

                            if selectedTheme == theme {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                        }
                        .foregroundStyle(selectedTheme == theme ? .black : .white)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(selectedTheme == theme ? AppPalette.highlight : AppPalette.card)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(selectedTheme == theme ? Color.clear : AppPalette.cardBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var generatedPreviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Generated Preview")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)

            Group {
                if let renderedPreviewImage {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(uiImage: renderedPreviewImage)
                            .resizable()
                            .scaledToFit()
                            .background(Color.black.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
                            )

                        Text("This is the final exported asset your audience will see.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AppPalette.secondaryText)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No preview generated yet")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                        Text("Generate the final share image first, then review it here before downloading or sharing.")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(AppPalette.secondaryText)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(AppPalette.card.opacity(0.76))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
            }
        }
    }

    private var captionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Caption")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)

            TextField("", text: $caption, prompt: Text(defaultCaption).foregroundStyle(AppPalette.secondaryText))
                .foregroundStyle(.white)
                .padding(16)
                .background(AppPalette.card)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
                )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(suggestedCaptions, id: \.self) { suggestion in
                        Button {
                            caption = suggestion
                        } label: {
                            Text(suggestion)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(AppPalette.card.opacity(0.92))
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var actionRow: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await renderShareAsset()
                }
            } label: {
                Label(renderedPreviewImage == nil ? "Generate Social Card" : "Refresh Social Card", systemImage: "wand.and.stars")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        LinearGradient(
                            colors: [AppPalette.highlight, Color(red: 0.85, green: 0.97, blue: 0.72)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isRenderingShareAsset)
            .opacity(isRenderingShareAsset ? 0.6 : 1)

            HStack(spacing: 12) {
                actionButton(
                    title: "Download",
                    systemImage: "arrow.down.circle",
                    disabled: renderedShareURL == nil || isRenderingShareAsset || isSavingToPhotos
                ) {
                    saveToPhotos()
                }

                Group {
                    if let renderedShareURL {
                        ShareLink(item: renderedShareURL) {
                            actionButtonLabel(
                                title: "Share",
                                systemImage: "square.and.arrow.up",
                                disabled: false
                            )
                        }
                        .buttonStyle(.plain)
                    } else {
                        actionButton(
                            title: "Share",
                            systemImage: "square.and.arrow.up",
                            disabled: true
                        ) {}
                    }
                }
            }
        }
    }

    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .scaleEffect(1.2)

                Text(loadingMessage)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
            .background(AppPalette.card.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
            )
        }
        .transition(.opacity)
    }

    private var loadingMessage: String {
        if isSavingToPhotos {
            return "Saving to Photos..."
        }
        return "Generating your share card..."
    }

    private func actionButton(title: String, systemImage: String, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            actionButtonLabel(title: title, systemImage: systemImage, disabled: disabled)
        }
        .disabled(disabled)
    }

    private func actionButtonLabel(title: String, systemImage: String, disabled: Bool) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(disabled ? AppPalette.secondaryText : .white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(AppPalette.card)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
            )
    }

    @MainActor
    private func renderShareAsset() async {
        isRenderingShareAsset = true
        defer { isRenderingShareAsset = false }

        let exportView = SharePreviewCard(
            countries: countries,
            theme: selectedTheme,
            caption: effectiveCaption,
            displayMode: .export
        )
        .frame(width: exportCanvasSize.width, height: exportCanvasSize.height)

        let renderer = ImageRenderer(content: exportView)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(exportCanvasSize)

        guard let image = renderer.uiImage, let data = image.pngData() else {
            alertMessage = "Couldn't generate the share image yet. Please try again."
            showingAlert = true
            return
        }

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("lifemap-share-\(exportCacheKey.hashValue).png")

        do {
            try data.write(to: fileURL, options: .atomic)
            renderedPreviewImage = image
            renderedShareURL = fileURL
        } catch {
            alertMessage = "The share image was rendered, but saving the file failed."
            showingAlert = true
        }
    }

    private func saveToPhotos() {
        guard let renderedShareURL else {
            alertMessage = "The share image isn't ready yet."
            showingAlert = true
            return
        }

        isSavingToPhotos = true
        PhotoSaveCoordinator.shared.saveImageFile(at: renderedShareURL) { success in
            isSavingToPhotos = false
            alertMessage = success ? "Saved to Photos." : "Saving to Photos failed. Check photo permissions and try again."
            showingAlert = true
        }
    }
}

private struct SharePreviewCard: View {
    enum DisplayMode {
        case editor
        case export
    }

    let countries: [CountryRecord]
    let theme: ShareTheme
    let caption: String
    var displayMode: DisplayMode = .editor

    private var visitedCount: Int {
        countries.filter { $0.status != nil }.count
    }

    var body: some View {
        ZStack {
            previewBackground
            decorativeBackground
            previewContent
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, layoutMetrics.outerHorizontalPadding)
        .padding(.vertical, layoutMetrics.outerVerticalPadding)
    }

    @ViewBuilder
    private var previewBackground: some View {
        palette.background
    }

    @ViewBuilder
    private var decorativeBackground: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [palette.glow.opacity(0.30), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: size.width * 0.52
                        )
                    )
                    .frame(width: size.width * 0.95, height: size.width * 0.95)
                    .offset(x: size.width * 0.25, y: -size.height * 0.10)

                RoundedRectangle(cornerRadius: 72, style: .continuous)
                    .fill(palette.panel.opacity(0.16))
                    .frame(width: size.width * 0.86, height: size.height * 0.24)
                    .blur(radius: 2)
                    .offset(x: -size.width * 0.10, y: size.height * 0.34)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var previewContent: some View {
        let metrics = layoutMetrics

        VStack(alignment: .leading, spacing: metrics.sectionSpacing) {
            topHeader(metrics: metrics)
            mapHero(metrics: metrics)
            statsStrip(metrics: metrics)
            quotePanel(metrics: metrics)
            Spacer(minLength: 0)
            footer(metrics: metrics)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func topHeader(metrics: ShareLayoutMetrics) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                Text(palette.eyebrow)
                    .font(.system(size: metrics.eyebrowSize, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.accent.opacity(0.96))
                    .tracking(1.2)

                Text(headerTitle)
                    .font(.system(size: metrics.titleSize, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 12) {
                Text("\(visitedCount)")
                    .font(.system(size: metrics.counterSize, weight: .heavy, design: .rounded))
                    .foregroundStyle(palette.primaryText)

                Text("Places mapped")
                    .font(.system(size: metrics.brandSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.secondaryText)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
            .background(palette.panel)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(palette.stroke, lineWidth: 1)
            )
            .frame(width: metrics.counterCardWidth, alignment: .trailing)
        }
    }

    @ViewBuilder
    private func mapHero(metrics: ShareLayoutMetrics) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Your world")
                    .font(.system(size: metrics.brandSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.primaryText)

                Spacer()

                Text("LifeMap")
                    .font(.system(size: metrics.mapMetaSize, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.secondaryText)
            }

            ShareMiniMap(
                countries: countries,
                selectedCountry: nil
            )
            .frame(maxWidth: .infinity)
            .frame(height: metrics.mapHeight)
            .clipShape(RoundedRectangle(cornerRadius: metrics.mapCorner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: metrics.mapCorner, style: .continuous)
                    .strokeBorder(palette.stroke, lineWidth: 1.2)
            )
        }
        .padding(22)
        .background(palette.panel)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .strokeBorder(palette.stroke, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func statsStrip(metrics: ShareLayoutMetrics) -> some View {
        HStack(spacing: 14) {
            posterStat(value: "\(visitedCount)", label: "Visited", tint: palette.accent)
            posterStat(value: "\(countries.filter { $0.status == .worked }.count)", label: "Worked", tint: palette.workedTint)
            posterStat(value: "\(countries.filter { $0.status == .lived }.count)", label: "Lived", tint: palette.livedTint)
        }
    }

    @ViewBuilder
    private func quotePanel(metrics: ShareLayoutMetrics) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Caption")
                .font(.system(size: metrics.brandSize, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.secondaryText)

            Text(caption.isEmpty ? defaultPosterCaption : caption)
                .font(.system(size: metrics.captionSize, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(palette.stroke)
                .frame(height: 1)

            HStack {
                Text("Share your map snapshot.")
                    .font(.system(size: metrics.footerSize, weight: .medium))
                    .foregroundStyle(palette.secondaryText)

                Spacer()

                Text("LifeMap")
                    .font(.system(size: metrics.footerSize, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.accent)
            }
        }
        .padding(24)
        .background(palette.panel)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(palette.stroke, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func footer(metrics: ShareLayoutMetrics) -> some View {
        HStack {
            Text(theme.title.uppercased())
                .font(.system(size: metrics.footerSize, weight: .bold, design: .rounded))
                .foregroundStyle(palette.secondaryText)
                .tracking(1.1)

            Spacer()

            Text("2026")
                .font(.system(size: metrics.footerSize, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.secondaryText)
        }
    }

    @ViewBuilder
    private func posterStat(value: String, label: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Capsule()
                .fill(tint)
                .frame(width: 28, height: 5)

            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(palette.primaryText)

            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(palette.panel)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(palette.stroke, lineWidth: 1)
        )
    }

    private var layoutMetrics: ShareLayoutMetrics {
        switch displayMode {
        case .editor:
            return .editor
        case .export:
            return .export
        }
    }

    private var headerTitle: String {
        switch theme {
        case .minimal:
            return "A quiet map of the places that shaped me"
        case .dark:
            return "Movement, work, and home"
        case .story:
            return "Places that became chapters"
        }
    }

    private var defaultPosterCaption: String {
        "A visual diary of the places that shaped me."
    }

    private var palette: SharePosterPalette {
        switch theme {
        case .minimal:
            return SharePosterPalette(
                background: LinearGradient(
                    colors: [Color(red: 0.09, green: 0.10, blue: 0.12), Color(red: 0.18, green: 0.19, blue: 0.22)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                panel: Color.white.opacity(0.07),
                stroke: Color.white.opacity(0.14),
                primaryText: Color.white,
                secondaryText: Color.white.opacity(0.68),
                accent: Color(red: 0.98, green: 0.86, blue: 0.61),
                glow: Color(red: 0.98, green: 0.86, blue: 0.61),
                workedTint: Color(red: 0.58, green: 0.80, blue: 1.0),
                livedTint: Color(red: 0.56, green: 0.88, blue: 0.72),
                eyebrow: "EDITORIAL POSTER"
            )
        case .dark:
            return SharePosterPalette(
                background: LinearGradient(
                    colors: [Color(red: 0.02, green: 0.08, blue: 0.14), Color(red: 0.05, green: 0.20, blue: 0.27)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                panel: Color.white.opacity(0.06),
                stroke: Color(red: 0.46, green: 0.86, blue: 1.0).opacity(0.24),
                primaryText: Color.white,
                secondaryText: Color.white.opacity(0.68),
                accent: Color(red: 0.46, green: 0.86, blue: 1.0),
                glow: Color(red: 0.33, green: 0.72, blue: 1.0),
                workedTint: Color(red: 0.73, green: 0.82, blue: 1.0),
                livedTint: Color(red: 0.43, green: 0.88, blue: 0.76),
                eyebrow: "MOTION REPORT"
            )
        case .story:
            return SharePosterPalette(
                background: LinearGradient(
                    colors: [Color(red: 0.16, green: 0.10, blue: 0.08), Color(red: 0.34, green: 0.19, blue: 0.13)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                panel: Color.white.opacity(0.07),
                stroke: Color(red: 1.0, green: 0.78, blue: 0.60).opacity(0.22),
                primaryText: Color.white,
                secondaryText: Color.white.opacity(0.70),
                accent: Color(red: 1.0, green: 0.78, blue: 0.60),
                glow: Color(red: 1.0, green: 0.62, blue: 0.36),
                workedTint: Color(red: 0.96, green: 0.70, blue: 0.48),
                livedTint: Color(red: 0.76, green: 0.88, blue: 0.56),
                eyebrow: "JOURNEY STORY"
            )
        }
    }
}

private struct ShareLayoutMetrics {
    let eyebrowSize: CGFloat
    let titleSize: CGFloat
    let subtitleSize: CGFloat
    let brandSize: CGFloat
    let counterSize: CGFloat
    let mapHeight: CGFloat
    let mapCorner: CGFloat
    let mapMetaSize: CGFloat
    let captionSize: CGFloat
    let footerSize: CGFloat
    let sectionSpacing: CGFloat
    let outerHorizontalPadding: CGFloat
    let outerVerticalPadding: CGFloat
    let counterCardWidth: CGFloat

    static let editor = ShareLayoutMetrics(
        eyebrowSize: 13,
        titleSize: 21,
        subtitleSize: 13,
        brandSize: 14,
        counterSize: 30,
        mapHeight: 238,
        mapCorner: 24,
        mapMetaSize: 11,
        captionSize: 18,
        footerSize: 12,
        sectionSpacing: 12,
        outerHorizontalPadding: 24,
        outerVerticalPadding: 24,
        counterCardWidth: 108
    )

    static let export = ShareLayoutMetrics(
        eyebrowSize: 13,
        titleSize: 21,
        subtitleSize: 13,
        brandSize: 14,
        counterSize: 30,
        mapHeight: 238,
        mapCorner: 24,
        mapMetaSize: 11,
        captionSize: 18,
        footerSize: 12,
        sectionSpacing: 12,
        outerHorizontalPadding: 24,
        outerVerticalPadding: 24,
        counterCardWidth: 108
    )
}

private struct SharePosterPalette {
    let background: LinearGradient
    let panel: Color
    let stroke: Color
    let primaryText: Color
    let secondaryText: Color
    let accent: Color
    let glow: Color
    let workedTint: Color
    let livedTint: Color
    let eyebrow: String
}

private struct WorldMapView: View {
    let countries: [CountryRecord]
    let selectedCountry: CountryRecord.ID?
    var showsHint = true
    var allowsPan = false
    var allowsZoom = false
    var allowsSelection = false
    var focusCoordinate: CLLocationCoordinate2D? = nil
    var focusSpan: MKCoordinateSpan? = nil
    var focusRect: MKMapRect? = nil
    var onSelect: ((CountryRecord) -> Void)? = nil

    var body: some View {
        ZStack {
            RealWorldMapRepresentable(
                countries: countries,
                selectedCountry: selectedCountry,
                allowsPan: allowsPan,
                allowsZoom: allowsZoom,
                allowsSelection: allowsSelection,
                focusCoordinate: focusCoordinate,
                focusSpan: focusSpan,
                focusRect: focusRect,
                onSelect: onSelect
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            LinearGradient(
                colors: [Color.white.opacity(0.04), Color.black.opacity(0.18)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            if showsHint {
                Text(allowsSelection ? "Tap place shapes" : "Real world map")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppPalette.secondaryText)
                    .padding(12)
            }
        }
    }
}

private struct RealWorldMapRepresentable: UIViewRepresentable {
    let countries: [CountryRecord]
    let selectedCountry: CountryRecord.ID?
    let allowsPan: Bool
    let allowsZoom: Bool
    let allowsSelection: Bool
    let focusCoordinate: CLLocationCoordinate2D?
    let focusSpan: MKCoordinateSpan?
    let focusRect: MKMapRect?
    var onSelect: ((CountryRecord) -> Void)?

    private static let defaultRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 18, longitude: 8),
        span: MKCoordinateSpan(latitudeDelta: 140, longitudeDelta: 320)
    )

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.mapType = .mutedStandard
        mapView.pointOfInterestFilter = .excludingAll
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.isPitchEnabled = false
        mapView.isRotateEnabled = false
        mapView.setRegion(Self.defaultRegion, animated: false)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        mapView.addGestureRecognizer(tap)

        context.coordinator.mapView = mapView
        context.coordinator.tapGesture = tap
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.onSelect = onSelect
        context.coordinator.countries = countries
        context.coordinator.selectedCountryID = selectedCountry
        context.coordinator.allowsSelection = allowsSelection
        context.coordinator.tapGesture?.isEnabled = allowsSelection
        mapView.isScrollEnabled = allowsPan
        mapView.isZoomEnabled = allowsZoom
        context.coordinator.syncFocus(on: mapView, coordinate: focusCoordinate, span: focusSpan, rect: focusRect)
        context.coordinator.render(on: mapView)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        weak var mapView: MKMapView?
        weak var tapGesture: UITapGestureRecognizer?
        var onSelect: ((CountryRecord) -> Void)?
        var countries: [CountryRecord] = []
        var selectedCountryID: CountryRecord.ID?
        var allowsSelection = false

        private var polygonOverlays: [CountryPolygon] = []
        private var annotationByName: [String: CountryAnnotation] = [:]
        private var lastZoomedCountryID: CountryRecord.ID?
        private var lastOverlaySignature: [OverlaySignature] = []
        private var lastAnnotationSignature: [AnnotationSignature] = []
        private var lastFocusCoordinate: CLLocationCoordinate2D?
        private var lastFocusRect: MKMapRect?

        func render(on mapView: MKMapView) {
            syncOverlays(on: mapView)
            syncAnnotations(on: mapView)
            syncSelectionZoom(on: mapView)

            for annotation in mapView.annotations {
                if let view = mapView.view(for: annotation) as? CountryMarkerView,
                   let annotation = annotation as? CountryAnnotation {
                    configure(view: view, for: annotation.country)
                }
            }
        }

        private func syncOverlays(on mapView: MKMapView) {
            let nextSignature = countries.map {
                OverlaySignature(id: $0.id, iso3: $0.iso3)
            }
            guard nextSignature != lastOverlaySignature else {
                refreshOverlaySelection(on: mapView)
                return
            }
            lastOverlaySignature = nextSignature

            mapView.removeOverlays(polygonOverlays)
            polygonOverlays = countries.compactMap { country -> [CountryPolygon]? in
                guard let boundary = CountryBoundaryStore.boundary(for: country) else { return nil }
                return boundary.polygons.map { coordinates in
                    var points = coordinates
                    let polygon = CountryPolygon(coordinates: &points, count: points.count)
                    polygon.country = country
                    return polygon
                }
            }
            .flatMap { $0 }
            mapView.addOverlays(polygonOverlays)
        }

        private func syncAnnotations(on mapView: MKMapView) {
            let annotatedCountries = countries.filter { $0.status != nil }
            let nextSignature = annotatedCountries.map {
                AnnotationSignature(id: $0.id, name: $0.name, coordinate: $0.coordinate)
            }

            let next = Dictionary(uniqueKeysWithValues: annotatedCountries.map { ($0.name, $0) })
            let stale = mapView.annotations.compactMap { $0 as? CountryAnnotation }.filter { next[$0.country.name] == nil }
            if !stale.isEmpty {
                mapView.removeAnnotations(stale)
                for annotation in stale {
                    annotationByName.removeValue(forKey: annotation.country.name)
                }
            }

            for country in annotatedCountries {
                if let existing = annotationByName[country.name] {
                    existing.country = country
                    if !mapView.annotations.contains(where: { ($0 as? CountryAnnotation)?.country.name == country.name }) {
                        mapView.addAnnotation(existing)
                    }
                } else {
                    let annotation = CountryAnnotation(country: country)
                    annotationByName[country.name] = annotation
                    mapView.addAnnotation(annotation)
                }
            }

            if nextSignature != lastAnnotationSignature {
                lastAnnotationSignature = nextSignature
            }

            for annotation in mapView.annotations {
                guard let countryAnnotation = annotation as? CountryAnnotation,
                      let view = mapView.view(for: countryAnnotation) as? CountryMarkerView else {
                    continue
                }
                configure(view: view, for: countryAnnotation.country)
            }
        }

        func syncFocus(on mapView: MKMapView, coordinate: CLLocationCoordinate2D?, span: MKCoordinateSpan?, rect: MKMapRect?) {
            if let rect, !rect.isNull {
                guard shouldUpdateFocus(to: rect) else { return }
                lastFocusRect = rect
                mapView.setVisibleMapRect(
                    rect,
                    edgePadding: UIEdgeInsets(top: 48, left: 28, bottom: 48, right: 28),
                    animated: false
                )
                return
            }

            guard let coordinate, CLLocationCoordinate2DIsValid(coordinate) else { return }
            guard shouldUpdateFocus(to: coordinate) else { return }
            lastFocusCoordinate = coordinate

            let region = MKCoordinateRegion(
                center: coordinate,
                span: span ?? MKCoordinateSpan(latitudeDelta: 12, longitudeDelta: 12)
            )
            mapView.setRegion(region, animated: false)
        }

        private func shouldUpdateFocus(to coordinate: CLLocationCoordinate2D) -> Bool {
            guard let lastFocusCoordinate else { return true }
            let distance = MKMapPoint(lastFocusCoordinate).distance(to: MKMapPoint(coordinate))
            return distance > 20_000
        }

        private func shouldUpdateFocus(to rect: MKMapRect) -> Bool {
            guard let lastFocusRect else { return true }
            let deltaX = abs(lastFocusRect.origin.x - rect.origin.x)
            let deltaY = abs(lastFocusRect.origin.y - rect.origin.y)
            let deltaWidth = abs(lastFocusRect.size.width - rect.size.width)
            let deltaHeight = abs(lastFocusRect.size.height - rect.size.height)
            return deltaX + deltaY + deltaWidth + deltaHeight > 50_000
        }

        private func refreshOverlaySelection(on mapView: MKMapView) {
            for overlay in polygonOverlays {
                if let iso3 = overlay.country?.iso3,
                   let latestCountry = countries.first(where: { $0.iso3 == iso3 }) {
                    overlay.country = latestCountry
                }
                if let renderer = mapView.renderer(for: overlay) as? MKPolygonRenderer {
                    renderer.invalidatePath()
                    renderer.fillColor = fillColor(for: overlay.country)
                    renderer.strokeColor = strokeColor(for: overlay.country)
                    renderer.lineWidth = lineWidth(for: overlay.country)
                }
            }
        }

        private func syncSelectionZoom(on mapView: MKMapView) {
            guard allowsSelection else {
                lastZoomedCountryID = nil
                return
            }

            guard selectedCountryID != lastZoomedCountryID else { return }
            lastZoomedCountryID = selectedCountryID

            guard let selectedCountryID,
                  let country = countries.first(where: { $0.id == selectedCountryID }),
                  let rect = CountryBoundaryStore.mapRect(for: country) else {
                return
            }

            mapView.setVisibleMapRect(
                rect,
                edgePadding: UIEdgeInsets(top: 64, left: 40, bottom: 64, right: 40),
                animated: true
            )
        }

        @objc
        func handleTap(_ gesture: UITapGestureRecognizer) {
            guard allowsSelection, let mapView else { return }
            let point = gesture.location(in: mapView)
            let tappedCoordinate = mapView.convert(point, toCoordinateFrom: mapView)

            for overlay in polygonOverlays.reversed() {
                guard let renderer = mapView.renderer(for: overlay) as? MKPolygonRenderer else { continue }
                if renderer.path == nil {
                    renderer.invalidatePath()
                }
                let mapPoint = MKMapPoint(tappedCoordinate)
                let rendererPoint = renderer.point(for: mapPoint)
                if let path = renderer.path, path.contains(rendererPoint), let country = overlay.country {
                    onSelect?(country)
                    return
                }
            }

            guard let fallbackCountry = nearestCountry(to: tappedCoordinate) else { return }
            onSelect?(fallbackCountry)
        }

        private func nearestCountry(to coordinate: CLLocationCoordinate2D) -> CountryRecord? {
            guard CLLocationCoordinate2DIsValid(coordinate), !countries.isEmpty else { return nil }

            let tappedLocation = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            return countries.min { lhs, rhs in
                let lhsDistance = tappedLocation.distance(from: CLLocation(latitude: lhs.latitude, longitude: lhs.longitude))
                let rhsDistance = tappedLocation.distance(from: CLLocation(latitude: rhs.latitude, longitude: rhs.longitude))
                return lhsDistance < rhsDistance
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let polygon = overlay as? CountryPolygon else {
                return MKOverlayRenderer(overlay: overlay)
            }

            let renderer = MKPolygonRenderer(polygon: polygon)
            renderer.fillColor = fillColor(for: polygon.country)
            renderer.strokeColor = strokeColor(for: polygon.country)
            renderer.lineWidth = lineWidth(for: polygon.country)
            return renderer
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let annotation = annotation as? CountryAnnotation else { return nil }

            let identifier = "country-marker"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? CountryMarkerView)
                ?? CountryMarkerView(annotation: annotation, reuseIdentifier: identifier)

            view.annotation = annotation
            view.canShowCallout = false
            view.displayPriority = .required
            configure(view: view, for: annotation.country)
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard allowsSelection, let annotation = view.annotation as? CountryAnnotation else { return }
            onSelect?(annotation.country)
        }

        private func configure(view: CountryMarkerView, for country: CountryRecord) {
            let tintColor = country.status?.uiColor ?? UIColor.white.withAlphaComponent(0.45)
            if let flag = country.displayFlag {
                view.update(content: .flag(flag), tintColor: tintColor, selected: country.id == selectedCountryID)
            } else {
                view.update(content: .monogram(markerMonogram(for: country)), tintColor: tintColor, selected: country.id == selectedCountryID)
            }
        }

        private func markerMonogram(for country: CountryRecord) -> String {
            switch country.iso3 {
            case "TWN":
                return "TW"
            case "HKG":
                return "HK"
            case "MAC":
                return "MO"
            case "PSE":
                return "PS"
            default:
                let words = country.displayName
                    .split(separator: " ")
                    .prefix(2)
                let letters = words.compactMap { $0.first }.map(String.init).joined()
                return letters.isEmpty ? String(country.iso3.prefix(2)) : letters.uppercased()
            }
        }

        private func fillColor(for country: CountryRecord?) -> UIColor {
            let isSelected = country?.id == selectedCountryID
            let baseColor = country?.status?.uiColor ?? UIColor.white.withAlphaComponent(0.3)
            return isSelected ? baseColor.withAlphaComponent(0.42) : baseColor.withAlphaComponent(country?.status == nil ? 0.10 : 0.22)
        }

        private func strokeColor(for country: CountryRecord?) -> UIColor {
            let isSelected = country?.id == selectedCountryID
            let baseColor = country?.status?.uiColor ?? UIColor.white.withAlphaComponent(0.3)
            return isSelected ? UIColor.white.withAlphaComponent(0.95) : baseColor.withAlphaComponent(0.78)
        }

        private func lineWidth(for country: CountryRecord?) -> CGFloat {
            country?.id == selectedCountryID ? 2.3 : 1.2
        }
    }
}

@MainActor
private final class CurrentLocationStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var coordinate: CLLocationCoordinate2D?
    @Published private(set) var placeLabel = "Locating nearby places..."

    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var hasRequestedLocation = false

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func requestLocation() {
        guard !hasRequestedLocation else { return }
        hasRequestedLocation = true

        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.requestLocation()
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            placeLabel = "Location access off, showing global view"
        @unknown default:
            placeLabel = "Showing global view"
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            placeLabel = "Location access off, showing global view"
        case .notDetermined:
            break
        @unknown default:
            placeLabel = "Showing global view"
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        coordinate = location.coordinate

        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            guard let self else { return }
            let placemark = placemarks?.first
            let city = placemark?.locality ?? placemark?.subAdministrativeArea
            let region = placemark?.administrativeArea ?? placemark?.country
            let parts = [city, region].compactMap { $0 }.filter { !$0.isEmpty }
            Task { @MainActor in
                self.placeLabel = parts.isEmpty ? "Near your current location" : parts.joined(separator: ", ")
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        placeLabel = "Showing global view"
    }
}

private struct OverlaySignature: Equatable {
    let id: CountryRecord.ID
    let iso3: String
}

private struct AnnotationSignature: Equatable {
    let id: CountryRecord.ID
    let name: String
    let coordinate: CLLocationCoordinate2D

    static func == (lhs: AnnotationSignature, rhs: AnnotationSignature) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.coordinate.latitude == rhs.coordinate.latitude &&
        lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}

private final class CountryAnnotation: NSObject, MKAnnotation {
    var country: CountryRecord

    init(country: CountryRecord) {
        self.country = country
    }

    var coordinate: CLLocationCoordinate2D { country.coordinate }
    var title: String? { country.displayName }
}

private final class CountryMarkerView: MKAnnotationView {
    enum Content {
        case flag(String)
        case monogram(String)
    }

    private let bubbleView = UIView()
    private let textLabel = UILabel()
    private let stemView = UIView()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        frame = CGRect(x: 0, y: 0, width: 34, height: 46)
        centerOffset = CGPoint(x: 0, y: -22)
        collisionMode = .circle
        backgroundColor = .clear

        bubbleView.frame = CGRect(x: 1, y: 0, width: 32, height: 32)
        bubbleView.layer.cornerRadius = 16
        bubbleView.layer.borderWidth = 1
        bubbleView.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
        bubbleView.layer.shadowColor = UIColor.black.cgColor
        bubbleView.layer.shadowOpacity = 0.22
        bubbleView.layer.shadowRadius = 8
        bubbleView.layer.shadowOffset = CGSize(width: 0, height: 4)
        addSubview(bubbleView)

        textLabel.frame = bubbleView.bounds
        textLabel.textAlignment = .center
        textLabel.adjustsFontSizeToFitWidth = true
        textLabel.minimumScaleFactor = 0.6
        bubbleView.addSubview(textLabel)

        stemView.frame = CGRect(x: 15, y: 28, width: 4, height: 12)
        stemView.layer.cornerRadius = 2
        addSubview(stemView)
    }

    func update(content: Content, tintColor: UIColor, selected: Bool) {
        bubbleView.backgroundColor = tintColor
        stemView.backgroundColor = tintColor
        transform = selected ? CGAffineTransform(scaleX: 1.14, y: 1.14) : .identity

        switch content {
        case .flag(let flag):
            textLabel.text = flag
            textLabel.font = .systemFont(ofSize: 18)
        case .monogram(let text):
            textLabel.text = text
            textLabel.font = .systemFont(ofSize: 12, weight: .bold)
        }

        textLabel.textColor = .white
    }
}

private final class CountryPolygon: MKPolygon {
    var country: CountryRecord?
}

private struct ShareMiniMap: View {
    let countries: [CountryRecord]
    let selectedCountry: CountryRecord.ID?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.05), Color.white.opacity(0.015)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                ShareRealMapBackdrop(countries: countries, selectedCountry: selectedCountry)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 12)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .shadow(color: Color.black.opacity(0.16), radius: 18, y: 10)
        }
    }
}

private struct ShareRealMapBackdrop: View {
    let countries: [CountryRecord]
    let selectedCountry: CountryRecord.ID?

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                let projection = projectionBounds(in: rect)

                context.stroke(backgroundGrid(in: projection), with: .color(Color.white.opacity(0.05)), lineWidth: 0.6)

                for boundary in CountryBoundaryStore.allBoundaries {
                    let country = boundary.iso3.flatMap { iso3 in
                        countries.first(where: { $0.iso3 == iso3 })
                    }
                    let path = projectedPath(for: boundary, in: projection)

                    if let status = country?.status {
                        let fillOpacity: CGFloat = selectedCountry == country?.id ? 0.70 : 0.42
                        context.fill(path, with: .color(status.color.opacity(fillOpacity)))
                        context.stroke(path, with: .color(Color.white.opacity(selectedCountry == country?.id ? 0.92 : 0.24)), lineWidth: selectedCountry == country?.id ? 1.4 : 0.7)
                    } else {
                        context.stroke(path, with: .color(Color.white.opacity(0.08)), lineWidth: 0.45)
                    }
                }
            }
        }
    }

    private func projectionBounds(in rect: CGRect) -> GeoProjection {
        let visited = countries.filter { $0.status != nil }

        guard !visited.isEmpty else {
            let paddedRect = rect.insetBy(dx: 8, dy: 10)
            return GeoProjection(
                minLongitude: -180,
                maxLongitude: 180,
                minLatitude: -70,
                maxLatitude: 85,
                rect: fittedProjectionRect(
                    in: paddedRect,
                    longitudeSpan: 360,
                    latitudeSpan: 155
                )
            )
        }

        let longitudes = visited.map(\.longitude)
        let latitudes = visited.map(\.latitude)

        let lonPadding = max(24.0, (longitudes.max()! - longitudes.min()!) * 0.45)
        let latPadding = max(18.0, (latitudes.max()! - latitudes.min()!) * 0.55)

        let minLongitude = max(-180, longitudes.min()! - lonPadding)
        let maxLongitude = min(180, longitudes.max()! + lonPadding)
        let minLatitude = max(-70, latitudes.min()! - latPadding)
        let maxLatitude = min(85, latitudes.max()! + latPadding)

        let paddedRect = rect.insetBy(dx: 8, dy: 10)
        let longitudeSpan = maxLongitude - minLongitude
        let latitudeSpan = maxLatitude - minLatitude

        return GeoProjection(
            minLongitude: minLongitude,
            maxLongitude: maxLongitude,
            minLatitude: minLatitude,
            maxLatitude: maxLatitude,
            rect: fittedProjectionRect(
                in: paddedRect,
                longitudeSpan: longitudeSpan,
                latitudeSpan: latitudeSpan
            )
        )
    }

    private func fittedProjectionRect(in rect: CGRect, longitudeSpan: Double, latitudeSpan: Double) -> CGRect {
        guard rect.width > 0, rect.height > 0 else { return rect }

        let safeLatitudeSpan = max(latitudeSpan, 1)
        let aspectRatio = min(max(longitudeSpan / safeLatitudeSpan, 1.2), 2.6)
        let rectAspectRatio = rect.width / rect.height

        if rectAspectRatio > aspectRatio {
            let width = rect.height * aspectRatio
            return CGRect(
                x: rect.midX - width / 2,
                y: rect.minY,
                width: width,
                height: rect.height
            )
        } else {
            let height = rect.width / aspectRatio
            return CGRect(
                x: rect.minX,
                y: rect.midY - height / 2,
                width: rect.width,
                height: height
            )
        }
    }

    private func backgroundGrid(in projection: GeoProjection) -> Path {
        var path = Path()
        let lonStep = max(10.0, projection.longitudeSpan / 4)
        let latStep = max(8.0, projection.latitudeSpan / 4)

        var lon = projection.minLongitude
        while lon <= projection.maxLongitude {
            path.move(to: projection.point(latitude: projection.minLatitude, longitude: lon))
            path.addLine(to: projection.point(latitude: projection.maxLatitude, longitude: lon))
            lon += lonStep
        }

        var lat = projection.minLatitude
        while lat <= projection.maxLatitude {
            path.move(to: projection.point(latitude: lat, longitude: projection.minLongitude))
            path.addLine(to: projection.point(latitude: lat, longitude: projection.maxLongitude))
            lat += latStep
        }

        return path
    }

    private func projectedPath(for boundary: CountryBoundary, in projection: GeoProjection) -> Path {
        var path = Path()

        for polygon in boundary.polygons where polygon.count > 1 {
            let points = polygon.map { coordinate in
                projection.point(latitude: coordinate.latitude, longitude: coordinate.longitude)
            }

            guard let first = points.first else { continue }
            path.move(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
            path.closeSubpath()
        }

        return path
    }
}

private struct GeoProjection {
    let minLongitude: Double
    let maxLongitude: Double
    let minLatitude: Double
    let maxLatitude: Double
    let rect: CGRect

    var longitudeSpan: Double { maxLongitude - minLongitude }
    var latitudeSpan: Double { maxLatitude - minLatitude }

    func point(latitude: Double, longitude: Double) -> CGPoint {
        let xRatio = longitudeSpan == 0 ? 0.5 : (longitude - minLongitude) / longitudeSpan
        let yRatio = latitudeSpan == 0 ? 0.5 : (maxLatitude - latitude) / latitudeSpan
        return CGPoint(
            x: rect.minX + rect.width * xRatio,
            y: rect.minY + rect.height * yRatio
        )
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .font(.system(size: 18, weight: .semibold))

            Text(value)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppPalette.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
    }
}

private struct RegionalProgressCard: View {
    @Binding var countries: [CountryRecord]
    @State private var expandedRegion: WorldRegion?

    private var regionalProgress: [(region: WorldRegion, visited: Int, total: Int)] {
        WorldRegion.allCases.map { region in
            let regionalCountries = countries.filter { $0.region == region }
            return (region, regionalCountries.filter { $0.status != nil }.count, regionalCountries.count)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Regional Progress")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

            ForEach(regionalProgress, id: \.region.id) { item in
                Button {
                    expandedRegion = expandedRegion == item.region ? nil : item.region
                } label: {
                    RegionProgressRow(
                        region: item.region,
                        visited: item.visited,
                        total: item.total,
                        isExpanded: expandedRegion == item.region
                    )
                }
                .buttonStyle(.plain)

                if expandedRegion == item.region {
                    let mappedCountries = countries
                        .filter { $0.region == item.region && $0.status != nil }
                        .sorted { $0.displayName < $1.displayName }

                    if mappedCountries.isEmpty {
                        Text("No mapped places in \(item.region.rawValue) yet.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(AppPalette.secondaryText)
                            .padding(.horizontal, 2)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(mappedCountries) { country in
                                PlaceListRow(country: country) {
                                    removeCountry(country.id)
                                }
                            }
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
        }
        .padding(18)
        .background(AppPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.18), value: expandedRegion)
    }

    private func removeCountry(_ id: CountryRecord.ID) {
        guard let index = countries.firstIndex(where: { $0.id == id }) else { return }
        countries[index].status = nil
    }
}

private struct RegionProgressRow: View {
    let region: WorldRegion
    let visited: Int
    let total: Int
    var isExpanded = false

    private var progress: Double {
        guard total > 0 else { return 0 }
        return Double(visited) / Double(total)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(region.rawValue)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)

                Spacer()

                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppPalette.secondaryText)

                Text("\(visited) / \(total)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppPalette.secondaryText)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [region.tint.opacity(0.7), region.tint],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(proxy.size.width * progress, progress > 0 ? 10 : 0))
                }
            }
            .frame(height: 10)
        }
        .padding(.vertical, 4)
    }
}

private enum AppPalette {
    static let background = LinearGradient(
        colors: [Color(red: 0.03, green: 0.04, blue: 0.06), Color(red: 0.07, green: 0.10, blue: 0.14)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let card = Color(red: 0.10, green: 0.12, blue: 0.18)
    static let cardBorder = Color.white.opacity(0.08)
    static let secondaryText = Color.white.opacity(0.62)
    static let accent = Color(red: 0.20, green: 0.53, blue: 0.99)
    static let highlight = Color(red: 0.38, green: 0.88, blue: 0.72)
    static let mutedMarker = Color.white.opacity(0.26)
}

@MainActor
private final class PhotoSaveCoordinator: NSObject {
    static let shared = PhotoSaveCoordinator()

    private var completion: ((Bool) -> Void)?

    func saveImageFile(at url: URL, completion: @escaping (Bool) -> Void) {
        self.completion = completion

        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard let self else { return }

            guard status == .authorized || status == .limited else {
                Task { @MainActor in
                    self.finish(success: false)
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: url, options: nil)
            }) { success, _ in
                Task { @MainActor in
                    self.finish(success: success)
                }
            }
        }
    }

    private func finish(success: Bool) {
        completion?(success)
        completion = nil
    }
}

private extension CountryRecord {
    static let seededStatuses: [String: CountryStatus] = [
        "CAN": .visited,
        "USA": .worked,
        "BRA": .visited,
        "GBR": .visited,
        "ZAF": .lived,
        "IND": .visited,
        "AUS": .visited
    ]

    static let initialData = CountryBoundaryStore.allCountries(statuses: seededStatuses)
    static let persistedData = CountryBoundaryStore.allCountries(statuses: CountryStatusStore.loadStatuses())

    static let sampleData: [CountryRecord] = [
        CountryRecord(name: "Canada", flag: "🇨🇦", iso3: "CAN", latitude: 56.1304, longitude: -106.3468, status: .visited),
        CountryRecord(name: "United States", flag: "🇺🇸", iso3: "USA", latitude: 37.0902, longitude: -95.7129, status: .worked),
        CountryRecord(name: "Mexico", flag: "🇲🇽", iso3: "MEX", latitude: 23.6345, longitude: -102.5528, status: nil),
        CountryRecord(name: "Brazil", flag: "🇧🇷", iso3: "BRA", latitude: -14.2350, longitude: -51.9253, status: .visited),
        CountryRecord(name: "United Kingdom", flag: "🇬🇧", iso3: "GBR", latitude: 55.3781, longitude: -3.4360, status: .visited),
        CountryRecord(name: "France", flag: "🇫🇷", iso3: "FRA", latitude: 46.2276, longitude: 2.2137, status: nil),
        CountryRecord(name: "Egypt", flag: "🇪🇬", iso3: "EGY", latitude: 26.8206, longitude: 30.8025, status: nil),
        CountryRecord(name: "South Africa", flag: "🇿🇦", iso3: "ZAF", latitude: -30.5595, longitude: 22.9375, status: .lived),
        CountryRecord(name: "India", flag: "🇮🇳", iso3: "IND", latitude: 20.5937, longitude: 78.9629, status: .visited),
        CountryRecord(name: "China", flag: "🇨🇳", iso3: "CHN", latitude: 35.8617, longitude: 104.1954, status: nil),
        CountryRecord(name: "Japan", flag: "🇯🇵", iso3: "JPN", latitude: 36.2048, longitude: 138.2529, status: nil),
        CountryRecord(name: "Australia", flag: "🇦🇺", iso3: "AUS", latitude: -25.2744, longitude: 133.7751, status: .visited)
    ]
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
