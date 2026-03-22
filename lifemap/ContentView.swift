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
            flag: nil
        ),
        "PSE": RegionDisplayMetadata(
            title: "Palestine",
            searchAliases: ["Palestine", "Palestinian Territories", "巴勒斯坦"],
            flag: nil
        ),
        "HKG": RegionDisplayMetadata(
            title: "Hong Kong",
            searchAliases: ["Hong Kong", "Hong Kong SAR", "香港"],
            flag: nil
        ),
        "MAC": RegionDisplayMetadata(
            title: "Macao",
            searchAliases: ["Macao", "Macau", "Macao SAR", "澳门", "澳門"],
            flag: nil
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
                        statsSection
                        explorationProgressSection
                        actionButtons
                        visitedCountriesSection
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

    private var regionalProgress: [(region: WorldRegion, visited: Int, total: Int)] {
        WorldRegion.allCases.map { region in
            let regionalCountries = countries.filter { $0.region == region }
            return (region, regionalCountries.filter { $0.status != nil }.count, regionalCountries.count)
        }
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
                showsHint: false,
                allowsPan: true,
                allowsZoom: true,
                allowsSelection: false,
                focusCoordinate: locationStore.coordinate,
                focusSpan: MKCoordinateSpan(latitudeDelta: 14, longitudeDelta: 14)
            )
                .frame(height: 330)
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
            StatCard(title: "Places", value: "\(visitedCount)", icon: "globe.europe.africa.fill", tint: AppPalette.accent)
            StatCard(title: "Worked", value: "\(workedCount)", icon: "briefcase.fill", tint: CountryStatus.worked.color)
            StatCard(title: "Lived", value: "\(livedCount)", icon: "house.fill", tint: CountryStatus.lived.color)
        }
    }

    private var explorationProgressSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Regional Progress")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

            ForEach(regionalProgress, id: \.region.id) { item in
                RegionProgressRow(region: item.region, visited: item.visited, total: item.total)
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

    private var visitedCountriesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Highlighted Places")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)

            if visitedCountries.isEmpty {
                Text("No places added yet. Start with somewhere you've visited and bring your map to life.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppPalette.secondaryText)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppPalette.card.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 12)], spacing: 12) {
                    ForEach(visitedCountries) { country in
                        HStack(spacing: 12) {
                            if let flag = country.displayFlag {
                                Text(flag)
                                    .font(.system(size: 28))
                            } else {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(AppPalette.highlight)
                                    .frame(width: 28)
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(country.displayName)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                if let status = country.status {
                                    Label(status.title, systemImage: status.icon)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(status.color)
                                }
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(AppPalette.card.opacity(0.9))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(AppPalette.cardBorder, lineWidth: 1)
                        )
                    }
                }
            }
        }
    }
}

private struct AddCountryView: View {
    @Binding var countries: [CountryRecord]
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var selectedCountryID: CountryRecord.ID?
    @State private var selectedStatus: CountryStatus = .visited

    private var filteredCountries: [CountryRecord] {
        if searchText.isEmpty {
            return countries
        }

        return countries.filter {
            $0.searchableTerms.contains { $0.localizedCaseInsensitiveContains(searchText) }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppPalette.background
                    .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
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
            }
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

            LazyVStack(spacing: 10) {
                ForEach(filteredCountries) { country in
                    Button {
                        selectedCountryID = country.id
                        selectedStatus = country.status ?? .visited
                    } label: {
                        HStack(spacing: 12) {
                            if let flag = country.displayFlag {
                                Text(flag)
                                    .font(.system(size: 24))
                            } else {
                                Image(systemName: "mappin.and.ellipse")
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

private struct ShareMapView: View {
    let countries: [CountryRecord]
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTheme: ShareTheme = .minimal
    @State private var caption = ""
    @State private var isRenderingShareAsset = false
    @State private var renderedShareURL: URL?
    @State private var renderedPreviewImage: UIImage?
    @State private var alertMessage = ""
    @State private var showingAlert = false

    private let exportSize = CGSize(width: 1080, height: 1920)

    private var visitedCount: Int {
        countries.filter { $0.status != nil }.count
    }

    private var nextCountry: CountryRecord? {
        countries.first(where: { $0.status == nil })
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

                        SharePreviewCard(
                            countries: countries,
                            theme: selectedTheme,
                            caption: effectiveCaption,
                            displayMode: .editor
                        )
                        .aspectRatio(9.0 / 16.0, contentMode: .fit)
                        .shadow(color: Color.black.opacity(0.28), radius: 26, y: 16)

                        themePicker
                        captionSection
                        actionRow
                        generatedPreviewSection
                    }
                    .padding(20)
                }

                if isRenderingShareAsset {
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

            Text("Turn your map into a vertical story card.")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text("Pick a template, edit the caption, then generate the final poster before downloading or sharing.")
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
                        VStack(alignment: .leading, spacing: 8) {
                            Text(theme.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Text(themeDescription(for: theme))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(selectedTheme == theme ? Color.black.opacity(0.72) : AppPalette.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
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

    private func themeDescription(for theme: ShareTheme) -> String {
        switch theme {
        case .minimal:
            return "Clean poster for reposts and profile highlights"
        case .dark:
            return "Stat-heavy card with progress energy"
        case .story:
            return "Narrative cover for social stories and captions"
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
                    disabled: renderedPreviewImage == nil || isRenderingShareAsset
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

                Text("Generating your share card...")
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
        .frame(width: exportSize.width, height: exportSize.height)

        let renderer = ImageRenderer(content: exportView)
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(exportSize)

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
        guard let renderedPreviewImage else {
            alertMessage = "The share image isn't ready yet."
            showingAlert = true
            return
        }

        PhotoSaveCoordinator.shared.save(image: renderedPreviewImage) { success in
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

    private var nextCountry: CountryRecord? {
        countries.first(where: { $0.status == nil })
    }

    var body: some View {
        ZStack {
            previewBackground
            previewContent
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(displayMode == .editor ? 24 : 0)
        .overlay(alignment: .topTrailing) {
            if displayMode == .editor {
                Label("Live Preview", systemImage: "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppPalette.highlight)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.black.opacity(0.20))
                    .clipShape(Capsule())
                    .padding(14)
            }
        }
    }

    @ViewBuilder
    private var previewBackground: some View {
        switch theme {
        case .minimal:
            LinearGradient(
                colors: [Color.black, AppPalette.card],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .dark:
            LinearGradient(
                colors: [Color(red: 0.03, green: 0.09, blue: 0.15), Color(red: 0.03, green: 0.25, blue: 0.34)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .story:
            LinearGradient(
                colors: [Color(red: 0.07, green: 0.11, blue: 0.09), Color(red: 0.12, green: 0.26, blue: 0.20)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    @ViewBuilder
    private var previewContent: some View {
        exportContent
    }

    @ViewBuilder
    private var exportContent: some View {
        let metrics = layoutMetrics
        
        switch theme {
        case .minimal:
            minimalDesign(metrics: metrics)
        case .dark:
            darkDesign(metrics: metrics)
        case .story:
            storyDesign(metrics: metrics)
        }
    }
    
    @ViewBuilder
    private func minimalDesign(metrics: ShareLayoutMetrics) -> some View {
        VStack(spacing: 0) {
            // Top section - Title
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("LifeMap")
                        .font(.system(size: displayMode == .export ? metrics.brandSize : 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))

                    Text("\(visitedCount) Places")
                        .font(.system(size: displayMode == .export ? metrics.titleSize : 24, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                // Decorative element
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.15), lineWidth: 1.5)
                        .frame(width: displayMode == .export ? 60 : 40, height: displayMode == .export ? 60 : 40)
                    Text("\(visitedCount)")
                        .font(.system(size: displayMode == .export ? 20 : 14, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .padding(.bottom, displayMode == .export ? 24 : 12)

            // Map section - Full width, prominent
            ShareMiniMap(
                countries: countries,
                selectedCountry: nil
            )
            .frame(maxWidth: .infinity)
            .frame(height: displayMode == .export ? metrics.mapHeight : 200)
            .clipShape(RoundedRectangle(cornerRadius: displayMode == .export ? metrics.mapCorner : 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: displayMode == .export ? metrics.mapCorner : 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
            .padding(.bottom, displayMode == .export ? 28 : 14)

            // Stats row
            HStack(spacing: displayMode == .export ? 20 : 10) {
                minimalStat(value: "\(visitedCount)", label: "Visited", icon: "globe")
                minimalStat(value: "\(countries.filter { $0.status == .worked }.count)", label: "Worked", icon: "briefcase.fill")
                minimalStat(value: "\(countries.filter { $0.status == .lived }.count)", label: "Lived", icon: "house.fill")
            }
            .padding(.bottom, displayMode == .export ? 32 : 14)

            // Caption section
            VStack(alignment: .leading, spacing: displayMode == .export ? 12 : 6) {
                if !caption.isEmpty {
                    Text(caption)
                        .font(.system(size: displayMode == .export ? metrics.captionSize : 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack {
                    Image(systemName: "sparkles")
                        .font(.system(size: displayMode == .export ? 12 : 10))
                    Text("Shared from LifeMap")
                        .font(.system(size: displayMode == .export ? metrics.footerSize : 11, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.4))
            }

            Spacer(minLength: 0)
        }
    }
    
    @ViewBuilder
    private func darkDesign(metrics: ShareLayoutMetrics) -> some View {
        ZStack {
            // Decorative gradient orbs (only for export)
            if displayMode == .export {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.blue.opacity(0.15), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 300
                        )
                    )
                    .frame(width: 400, height: 400)
                    .position(x: 200, y: 300)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.purple.opacity(0.1), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 250
                        )
                    )
                    .frame(width: 300, height: 300)
                    .position(x: 900, y: 600)
            }

            VStack(spacing: 0) {
                // Header with progress
                HStack {
                    VStack(alignment: .leading, spacing: displayMode == .export ? 6 : 4) {
                        Text("WORLD EXPLORER")
                            .font(.system(size: displayMode == .export ? 14 : 11, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.blue.opacity(0.8))
                            .tracking(2)

                        Text("\(visitedCount)")
                            .font(.system(size: displayMode == .export ? 72 : 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Text("of 195 countries")
                            .font(.system(size: displayMode == .export ? metrics.subtitleSize : 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.5))
                    }

                    Spacer()

                    // Progress ring
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.1), lineWidth: displayMode == .export ? 8 : 4)
                            .frame(width: displayMode == .export ? 100 : 50, height: displayMode == .export ? 100 : 50)

                        Circle()
                            .trim(from: 0, to: CGFloat(min(1.0, Double(visitedCount) / 195.0)))
                            .stroke(
                                LinearGradient(colors: [.blue, .purple], startPoint: .top, endPoint: .bottom),
                                style: StrokeStyle(lineWidth: displayMode == .export ? 8 : 4, lineCap: .round)
                            )
                            .frame(width: displayMode == .export ? 100 : 50, height: displayMode == .export ? 100 : 50)
                            .rotationEffect(.degrees(-90))

                        Text("\(Int(Double(visitedCount) / 195.0 * 100))%")
                            .font(.system(size: displayMode == .export ? 20 : 10, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .padding(.bottom, displayMode == .export ? 32 : 14)

                // Map
                ShareMiniMap(
                    countries: countries,
                    selectedCountry: nil
                )
                .frame(maxWidth: .infinity)
                .frame(height: displayMode == .export ? metrics.mapHeight : 200)
                .clipShape(RoundedRectangle(cornerRadius: displayMode == .export ? metrics.mapCorner : 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: displayMode == .export ? metrics.mapCorner : 16, style: .continuous)
                        .strokeBorder(Color.blue.opacity(0.3), lineWidth: 1.5)
                )
                .padding(.bottom, displayMode == .export ? 28 : 14)

                // Next destination hint
                if let next = nextCountry {
                    HStack(spacing: 12) {
                        Image(systemName: "airplane.circle.fill")
                            .font(.system(size: displayMode == .export ? 24 : 16))
                            .foregroundStyle(.blue)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Next stop")
                                .font(.system(size: displayMode == .export ? 12 : 10, weight: .medium))
                                .foregroundStyle(.white.opacity(0.5))
                            Text("\(next.displayName) \(next.displayFlag ?? "")")
                                .font(.system(size: displayMode == .export ? 18 : 13, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        Spacer()
                    }
                    .padding(.horizontal, displayMode == .export ? 20 : 12)
                    .padding(.vertical, displayMode == .export ? 16 : 10)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.bottom, displayMode == .export ? 24 : 12)
                }

                // Stats
                HStack(spacing: displayMode == .export ? 16 : 10) {
                    darkStatCard(value: "\(visitedCount)", label: "Visited", color: .blue)
                    darkStatCard(value: "\(countries.filter { $0.status == .worked }.count)", label: "Worked", color: .purple)
                    darkStatCard(value: "\(countries.filter { $0.status == .lived }.count)", label: "Lived", color: .green)
                }
                .padding(.bottom, displayMode == .export ? 28 : 14)

                // Footer
                VStack(spacing: 8) {
                    if !caption.isEmpty {
                        Text(caption)
                            .font(.system(size: displayMode == .export ? metrics.captionSize : 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.center)
                    }

                    Text("LifeMap · 2026")
                        .font(.system(size: displayMode == .export ? metrics.footerSize : 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.35))
                }

                Spacer(minLength: 0)
            }
        }
    }
    
    @ViewBuilder
    private func storyDesign(metrics: ShareLayoutMetrics) -> some View {
        VStack(spacing: 0) {
            // Map section first - the hero
            ShareMiniMap(
                countries: countries,
                selectedCountry: nil
            )
            .frame(maxWidth: .infinity)
            .frame(height: displayMode == .export ? metrics.mapHeight : 200)
            .clipShape(RoundedRectangle(cornerRadius: displayMode == .export ? metrics.mapCorner : 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: displayMode == .export ? metrics.mapCorner : 16, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.green.opacity(0.3), Color.teal.opacity(0.15), Color.green.opacity(0.3)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
            .padding(.bottom, displayMode == .export ? 24 : 12)

            // Journey stats with icons
            HStack(spacing: displayMode == .export ? 20 : 12) {
                storyStatItem(value: "\(visitedCount)", label: "Countries", icon: "globe.americas.fill")

                if displayMode == .export {
                    Rectangle()
                        .fill(Color.white.opacity(0.15))
                        .frame(width: 1, height: 40)
                }

                storyStatItem(value: "\(countries.filter { $0.status == .worked }.count)", label: "Worked", icon: "briefcase.fill")

                if displayMode == .export {
                    Rectangle()
                        .fill(Color.white.opacity(0.15))
                        .frame(width: 1, height: 40)
                }

                storyStatItem(value: "\(countries.filter { $0.status == .lived }.count)", label: "Lived", icon: "house.fill")
            }
            .padding(.bottom, displayMode == .export ? 24 : 12)

            // Personal caption area
            VStack(spacing: displayMode == .export ? 12 : 8) {
                if !caption.isEmpty {
                    Image(systemName: "quote.opening")
                        .font(.system(size: displayMode == .export ? 16 : 12))
                        .foregroundStyle(.white.opacity(0.3))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Text(caption)
                        .font(.system(size: displayMode == .export ? metrics.captionSize : 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                    
                    Image(systemName: "quote.closing")
                        .font(.system(size: displayMode == .export ? 16 : 12))
                        .foregroundStyle(.white.opacity(0.3))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    Text("Collecting moments, one country at a time.")
                        .font(.system(size: displayMode == .export ? metrics.captionSize : 14, weight: .medium, design: .serif))
                        .foregroundStyle(.white.opacity(0.6))
                        .italic()
                        .multilineTextAlignment(.center)
                }

                if displayMode == .export {
                    Divider()
                        .background(Color.white.opacity(0.15))
                        .padding(.horizontal, 80)

                    HStack(spacing: 8) {
                        ForEach(0..<min(5, visitedCount), id: \.self) { _ in
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(Color.yellow.opacity(0.7))
                        }
                    }
                }

                Text("My Journey · 2026")
                    .font(.system(size: displayMode == .export ? metrics.footerSize : 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.4))
                    .tracking(1)
            }

            Spacer(minLength: 0)
        }
    }
    
    @ViewBuilder
    private func minimalStat(value: String, label: String, icon: String) -> some View {
        HStack(spacing: displayMode == .export ? 12 : 8) {
            Image(systemName: icon)
                .font(.system(size: displayMode == .export ? 18 : 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .frame(width: displayMode == .export ? 32 : 24)

            VStack(alignment: .leading, spacing: displayMode == .export ? 2 : 1) {
                Text(value)
                    .font(.system(size: displayMode == .export ? 28 : 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(label)
                    .font(.system(size: displayMode == .export ? 13 : 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }

            Spacer(minLength: 0)
        }
        .padding(displayMode == .export ? 16 : 10)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: displayMode == .export ? 14 : 10, style: .continuous))
    }

    @ViewBuilder
    private func darkStatCard(value: String, label: String, color: Color) -> some View {
        VStack(spacing: displayMode == .export ? 8 : 4) {
            Text(value)
                .font(.system(size: displayMode == .export ? 32 : 20, weight: .bold, design: .rounded))
                .foregroundStyle(color)
            Text(label)
                .font(.system(size: displayMode == .export ? 13 : 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, displayMode == .export ? 18 : 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(color.opacity(0.1))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(color.opacity(0.3), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func storyStatItem(value: String, label: String, icon: String) -> some View {
        VStack(spacing: displayMode == .export ? 10 : 6) {
            Image(systemName: icon)
                .font(.system(size: displayMode == .export ? 24 : 18))
                .foregroundStyle(.white.opacity(0.6))

            Text(value)
                .font(.system(size: displayMode == .export ? 32 : 20, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Text(label)
                .font(.system(size: displayMode == .export ? 13 : 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(width: displayMode == .export ? 100 : 70)
    }

    private var layoutMetrics: ShareLayoutMetrics {
        displayMode == .export ? .export : .editor
    }
}

private struct ShareLayoutMetrics {
    let eyebrowSize: CGFloat
    let titleSize: CGFloat
    let subtitleSize: CGFloat
    let brandSize: CGFloat
    let mapHeight: CGFloat
    let mapCorner: CGFloat
    let captionSize: CGFloat
    let footerSize: CGFloat

    static let editor = ShareLayoutMetrics(
        eyebrowSize: 14,
        titleSize: 34,
        subtitleSize: 16,
        brandSize: 16,
        mapHeight: 170,
        mapCorner: 22,
        captionSize: 18,
        footerSize: 12
    )

    static let export = ShareLayoutMetrics(
        eyebrowSize: 22,
        titleSize: 56,
        subtitleSize: 18,
        brandSize: 20,
        mapHeight: 1200,
        mapCorner: 28,
        captionSize: 28,
        footerSize: 16
    )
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
        context.coordinator.syncFocus(on: mapView, coordinate: focusCoordinate, span: focusSpan)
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

        func render(on mapView: MKMapView) {
            syncOverlays(on: mapView)
            syncAnnotations(on: mapView)
            syncSelectionZoom(on: mapView)

            for annotation in mapView.annotations {
                if let view = mapView.view(for: annotation) as? MKMarkerAnnotationView,
                   let annotation = annotation as? CountryAnnotation {
                    configure(view: view, for: annotation.country)
                }
            }
        }

        private func syncOverlays(on mapView: MKMapView) {
            let nextSignature = countries.map {
                OverlaySignature(id: $0.id, iso3: $0.iso3, status: $0.status)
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
                AnnotationSignature(id: $0.id, name: $0.name, coordinate: $0.coordinate, status: $0.status)
            }
            guard nextSignature != lastAnnotationSignature else { return }
            lastAnnotationSignature = nextSignature

            let next = Dictionary(uniqueKeysWithValues: annotatedCountries.map { ($0.name, $0) })
            let stale = mapView.annotations.compactMap { $0 as? CountryAnnotation }.filter { next[$0.country.name] == nil }
            if !stale.isEmpty {
                mapView.removeAnnotations(stale)
            }

            for country in annotatedCountries {
                if let existing = annotationByName[country.name] {
                    existing.country = country
                } else {
                    let annotation = CountryAnnotation(country: country)
                    annotationByName[country.name] = annotation
                    mapView.addAnnotation(annotation)
                }
            }
        }

        func syncFocus(on mapView: MKMapView, coordinate: CLLocationCoordinate2D?, span: MKCoordinateSpan?) {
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

        private func refreshOverlaySelection(on mapView: MKMapView) {
            for overlay in polygonOverlays {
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
                  let boundary = CountryBoundaryStore.boundary(for: country),
                  let rect = mapRect(for: boundary) else {
                return
            }

            mapView.setVisibleMapRect(
                rect,
                edgePadding: UIEdgeInsets(top: 64, left: 40, bottom: 64, right: 40),
                animated: true
            )
        }

        private func mapRect(for boundary: CountryBoundary) -> MKMapRect? {
            var rect: MKMapRect?

            for polygon in boundary.polygons {
                for coordinate in polygon {
                    let point = MKMapPoint(coordinate)
                    let pointRect = MKMapRect(
                        origin: point,
                        size: MKMapSize(width: 0, height: 0)
                    )
                    rect = rect.map { $0.union(pointRect) } ?? pointRect
                }
            }

            guard let rect, !rect.isNull else { return nil }

            let minWidth = MKMapSize(width: 450_000, height: 450_000)
            let padded = rect.insetBy(dx: -rect.size.width * 0.18, dy: -rect.size.height * 0.18)

            if padded.size.width < minWidth.width || padded.size.height < minWidth.height {
                let width = max(padded.size.width, minWidth.width)
                let height = max(padded.size.height, minWidth.height)
                return MKMapRect(
                    x: padded.midX - width / 2,
                    y: padded.midY - height / 2,
                    width: width,
                    height: height
                )
            }

            return padded
        }

        @objc
        func handleTap(_ gesture: UITapGestureRecognizer) {
            guard allowsSelection, let mapView else { return }
            let point = gesture.location(in: mapView)

            for overlay in polygonOverlays.reversed() {
                guard let renderer = mapView.renderer(for: overlay) as? MKPolygonRenderer else { continue }
                if renderer.path == nil {
                    renderer.invalidatePath()
                }
                let mapPoint = MKMapPoint(mapView.convert(point, toCoordinateFrom: mapView))
                let rendererPoint = renderer.point(for: mapPoint)
                if let path = renderer.path, path.contains(rendererPoint), let country = overlay.country {
                    onSelect?(country)
                    return
                }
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
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: identifier)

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

        private func configure(view: MKMarkerAnnotationView, for country: CountryRecord) {
            view.markerTintColor = country.status?.uiColor ?? UIColor.white.withAlphaComponent(0.45)
            view.glyphText = country.displayFlag ?? "•"
            view.glyphTintColor = .white
            view.transform = country.id == selectedCountryID ? CGAffineTransform(scaleX: 1.14, y: 1.14) : .identity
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
    let status: CountryStatus?
}

private struct AnnotationSignature: Equatable {
    let id: CountryRecord.ID
    let name: String
    let coordinate: CLLocationCoordinate2D
    let status: CountryStatus?

    static func == (lhs: AnnotationSignature, rhs: AnnotationSignature) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.coordinate.latitude == rhs.coordinate.latitude &&
        lhs.coordinate.longitude == rhs.coordinate.longitude &&
        lhs.status == rhs.status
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
            return GeoProjection(minLongitude: -180, maxLongitude: 180, minLatitude: -70, maxLatitude: 85, rect: rect.insetBy(dx: 8, dy: 10))
        }

        let longitudes = visited.map(\.longitude)
        let latitudes = visited.map(\.latitude)

        let lonPadding = max(24.0, (longitudes.max()! - longitudes.min()!) * 0.45)
        let latPadding = max(18.0, (latitudes.max()! - latitudes.min()!) * 0.55)

        let minLongitude = max(-180, longitudes.min()! - lonPadding)
        let maxLongitude = min(180, longitudes.max()! + lonPadding)
        let minLatitude = max(-70, latitudes.min()! - latPadding)
        let maxLatitude = min(85, latitudes.max()! + latPadding)

        return GeoProjection(
            minLongitude: minLongitude,
            maxLongitude: maxLongitude,
            minLatitude: minLatitude,
            maxLatitude: maxLatitude,
            rect: rect.insetBy(dx: 8, dy: 10)
        )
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

private struct RegionProgressRow: View {
    let region: WorldRegion
    let visited: Int
    let total: Int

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

    func save(image: UIImage, completion: @escaping (Bool) -> Void) {
        self.completion = completion
        UIImageWriteToSavedPhotosAlbum(
            image,
            self,
            #selector(image(_:didFinishSavingWithError:contextInfo:)),
            nil
        )
    }

    @objc
    private func image(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeMutableRawPointer?) {
        completion?(error == nil)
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
