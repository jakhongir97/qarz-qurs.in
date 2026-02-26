import Foundation
import Testing
@testable import WePay

@Suite("Contacts and Users ViewModel Network Behavior")
@MainActor
struct ContactsAndUsersViewModelNetworkTests {
    @Test("fetchContacts uses injected API client")
    func testFetchContactsUsesInjectedClient() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 1,
                        "first_name": "Ali",
                        "last_name": "Valiyev",
                        "phone": "998901112233"
                    ]
                ],
                "total": 1
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ContactsViewModel(
            apiClient: apiClient,
            phoneCollector: { [] }
        )

        await viewModel.fetchContacts()

        #expect(viewModel.contacts.map(\.id) == [1])
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/contacts")
    }

    @Test("syncDeviceContacts posts phones and refreshes contacts list")
    func testSyncDeviceContactsPostsPhonesAndRefreshes() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: [:])
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 10,
                        "first_name": "Dilshod",
                        "last_name": "Karimov",
                        "phone": "998997001122"
                    ],
                    [
                        "id": 11,
                        "first_name": "Nodira",
                        "last_name": "Saidova",
                        "phone": "998933334455"
                    ]
                ],
                "total": 2
            ]
        )

        var collectorCalled = false
        let phones = ["998901234567", "998909998877"]
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ContactsViewModel(
            apiClient: apiClient,
            phoneCollector: {
                collectorCalled = true
                return phones
            }
        )

        let success = await viewModel.syncDeviceContacts()

        #expect(success)
        #expect(collectorCalled)
        #expect(viewModel.contacts.map(\.id) == [10, 11])
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.syncStatusMessage != nil)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        #expect(requests[0].httpMethod == "POST")
        #expect(requests[0].url?.path == "/api/contacts/sync")
        #expect(requests[1].httpMethod == "GET")
        #expect(requests[1].url?.path == "/api/contacts")

        let syncBody = try requestJSON(from: requests[0])
        let bodyPhones = (syncBody["phones"] as? [String]) ?? []
        #expect(bodyPhones == phones)
    }

    @Test("inviteContact posts phone and stores invite link")
    func testInviteContactPostsPhone() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "invite_link": "https://example.com/invite/abc"
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ContactsViewModel(
            apiClient: apiClient,
            phoneCollector: { [] }
        )

        let success = await viewModel.inviteContact(phone: "998901234567")

        #expect(success)
        #expect(viewModel.inviteLink == "https://example.com/invite/abc")
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/contacts/invite")
        let body = try requestJSON(from: request)
        #expect(body["phone"] as? String == "998901234567")
    }

    @Test("fetchUsers uses injected API client")
    func testFetchUsersUsesInjectedClient() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 88,
                        "first_name": "Jamshid",
                        "last_name": "Yusupov"
                    ]
                ],
                "total": 1
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = UsersViewModel(apiClient: apiClient)

        await viewModel.fetchUsers()

        #expect(viewModel.users.map(\.id) == [88])
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/users")
    }

    private func requestJSON(from request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}

private actor ContactsUsersHTTPStub {
    private struct StubbedResponse {
        let statusCode: Int
        let jsonObject: Any
    }

    private var queue: [StubbedResponse] = []
    private var requests: [URLRequest] = []

    func enqueue(statusCode: Int, jsonObject: Any) {
        queue.append(StubbedResponse(statusCode: statusCode, jsonObject: jsonObject))
    }

    func respond(to request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)

        let response = queue.isEmpty
            ? StubbedResponse(statusCode: 500, jsonObject: ["message": "missing_stub_response"])
            : queue.removeFirst()

        let payload = try JSONSerialization.data(withJSONObject: response.jsonObject)
        let url = request.url ?? URL(string: "http://localhost:8000/api/fallback")!
        let urlResponse = try #require(
            HTTPURLResponse(
                url: url,
                statusCode: response.statusCode,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )
        )

        return (payload, urlResponse)
    }

    func capturedRequests() -> [URLRequest] {
        requests
    }
}
