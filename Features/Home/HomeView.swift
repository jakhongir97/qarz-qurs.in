
import SwiftUI

struct HomeView: View {
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        List {
            Section {
                VStack(spacing: 12) {
                    Text("Total Balance")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    Text("$0.00")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .padding(.vertical, 20)
            }
            
            Section {
                HStack {
                    Label("You Owe", systemImage: "arrow.down.circle.fill")
                        .symbolRenderingMode(.multicolor)
                    Spacer()
                    Text("$0.00")
                        .bold()
                        .foregroundStyle(.red)
                }
                
                HStack {
                    Label("Owed to You", systemImage: "arrow.up.circle.fill")
                        .symbolRenderingMode(.multicolor)
                    Spacer()
                    Text("$0.00")
                        .bold()
                        .foregroundStyle(.green)
                }
            } header: {
                Text("Summary")
            }
            
            Section {
                if let user = appState.currentUser {
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .font(.title)
                            .foregroundStyle(.tint)
                        
                        VStack(alignment: .leading) {
                            Text("Welcome")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if let firstName = user.firstName {
                                Text(firstName)
                                    .font(.headline)
                            } else {
                                Text(user.phone ?? "User")
                                    .font(.headline)
                            }
                        }
                    }
                }
            } header: {
                Text("Account")
            }
        }
        .navigationTitle("Qarz-Qurs")
        .listStyle(.insetGrouped)
    }
}
