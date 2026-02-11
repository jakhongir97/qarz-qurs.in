import SwiftUI

@MainActor
final class APIToolsViewModel: ObservableObject {
    @Published var enums: AppEnumsResponse?
    @Published var isLoadingEnums = false
    @Published var isResettingDB = false
    @Published var infoMessage: String?
    @Published var errorMessage: String?

    func fetchEnums() async {
        isLoadingEnums = true
        infoMessage = nil
        errorMessage = nil

        do {
            let response: AppEnumsResponse = try await APIClient.shared.request(.enums)
            enums = response
            infoMessage = "Enums synced from server."
            isLoadingEnums = false
        } catch {
            isLoadingEnums = false
            errorMessage = readableMessage(for: error)
        }
    }

    func resetDatabase() async {
        isResettingDB = true
        infoMessage = nil
        errorMessage = nil

        do {
            try await APIClient.shared.requestVoid(.systemDBReset, method: "POST")
            infoMessage = "System DB reset endpoint executed."
            isResettingDB = false
        } catch {
            isResettingDB = false
            errorMessage = readableMessage(for: error)
        }
    }

    private func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let description = apiError.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}

struct APIToolsView: View {
    @StateObject private var viewModel = APIToolsViewModel()
    @State private var showDBResetConfirmation = false

    var body: some View {
        List {
            Section("Enums Endpoint") {
                Button {
                    Task { await viewModel.fetchEnums() }
                } label: {
                    HStack {
                        Text("Fetch /api/enums")
                        Spacer()
                        if viewModel.isLoadingEnums {
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isLoadingEnums)

                if let enums = viewModel.enums {
                    EnumGroupCard(title: "Debts", values: enums.debts)
                    EnumGroupCard(title: "Expenses", values: enums.expenses)
                    EnumGroupCard(title: "Expense Bundles", values: enums.expenseBundles)
                    EnumGroupCard(title: "Payments", values: enums.payments)
                }
            }

            Section("System Endpoint") {
                Button(role: .destructive) {
                    showDBResetConfirmation = true
                } label: {
                    HStack {
                        Text("Run /api/system/db-reset")
                        Spacer()
                        if viewModel.isResettingDB {
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isResettingDB)

                Text("Use only for test/dev environments.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let infoMessage = viewModel.infoMessage {
                Section("Status") {
                    Text(infoMessage)
                        .foregroundStyle(.secondary)
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section("Error") {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("API Tools")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Reset Database?", isPresented: $showDBResetConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                Task { await viewModel.resetDatabase() }
            }
        } message: {
            Text("This calls /api/system/db-reset and may wipe backend test data.")
        }
    }
}

private struct EnumGroupCard: View {
    let title: String
    let values: [String: APIEnumValue]?

    private var sortedEntries: [(String, String)] {
        (values ?? [:])
            .map { ($0.key, $0.value.displayText) }
            .sorted { $0.0 < $1.0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            if sortedEntries.isEmpty {
                Text("No values")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sortedEntries, id: \.0) { entry in
                    HStack {
                        Text(entry.0)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(entry.1)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.primary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}
