import XCTest
import RxSwift
import APIKit
@testable import RxSwiftMVVM

final class RxSwiftMVVMTests: XCTestCase {
    private let disposeBag = DisposeBag()

    func testSearchResponseAcceptsNullAndMissingDescriptions() throws {
        for description in [NSNull(), nil] as [Any?] {
            var repository: [String: Any] = [
                "id": 1,
                "full_name": "owner/repository",
                "stargazers_count": 10,
                "html_url": "https://github.com/owner/repository"
            ]
            repository["description"] = description
            let data = try JSONSerialization.data(withJSONObject: ["items": [repository]])

            let response = try JSONDecoder().decode(SearchRepositoriesResponse.self, from: data)

            XCTAssertEqual(response.items.count, 1)
            XCTAssertNil(response.items.first?.description)
        }
    }

    func testRequestUsesAnExplicitPageSize() {
        let request = GitHubApi.SearchRequest(language: "RxSwift", page: 2)
        let parameters = request.parameters as? [String: Any]

        XCTAssertEqual(parameters?["q"] as? String, "RxSwift")
        XCTAssertEqual(parameters?["page"] as? String, "2")
        XCTAssertEqual(parameters?["per_page"] as? Int, 100)
    }

    func testStopsAfterAnEmptyFirstPage() {
        var requestedPages = [Int]()
        let list = makeList { request in
            requestedPages.append(request.page)
            return .just([])
        }

        loadNextPage(list)
        assertIgnoresTriggers(list.outputs.isLoading) {
            list.inputs.reachedBottomTrigger.onNext(())
        }

        XCTAssertEqual(requestedPages, [1])
    }

    func testAppendsUniqueRepositoriesAndStopsAfterAShortPage() {
        var requestedPages = [Int]()
        var repositories = [GitHubRepository]()
        let list = makeList { request in
            requestedPages.append(request.page)
            return .just(request.page == 1
                ? self.makeRepositories(startingAt: 1, count: 100)
                : self.makeRepositories(startingAt: 100, count: 2))
        }
        list.outputs.gitHubRepositories.asObservable()
            .subscribe(onNext: { repositories = $0 })
            .disposed(by: disposeBag)

        loadNextPage(list)
        loadNextPage(list)
        assertIgnoresTriggers(list.outputs.isLoading) {
            list.inputs.reachedBottomTrigger.onNext(())
        }

        XCTAssertEqual(requestedPages, [1, 2])
        XCTAssertEqual(repositories.map { $0.id }, Array(1...101))
    }

    func testRetriesTheFailedPageAndKeepsExistingRepositoriesAndUnderlyingError() {
        var requestedPages = [Int]()
        var errors = [NSError]()
        var repositories = [GitHubRepository]()
        let networkError = NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)
        let list = makeList { request in
            requestedPages.append(request.page)
            if requestedPages.count == 2 { return .error(SessionTaskError.connectionError(networkError)) }
            return .just(request.page == 1
                ? self.makeRepositories(startingAt: 1, count: 100)
                : self.makeRepositories(startingAt: 101, count: 1))
        }
        list.outputs.error.subscribe(onNext: { errors.append($0) }).disposed(by: disposeBag)
        list.outputs.gitHubRepositories.asObservable()
            .subscribe(onNext: { repositories = $0 })
            .disposed(by: disposeBag)

        loadNextPage(list)
        waitForRequest(list.outputs.isLoading, result: list.outputs.error) {
            list.inputs.reachedBottomTrigger.onNext(())
        }

        XCTAssertEqual(repositories.map { $0.id }, Array(1...100))
        loadNextPage(list)

        XCTAssertEqual(requestedPages, [1, 2, 2])
        XCTAssertEqual(errors.count, 1)
        XCTAssertEqual(errors.first?.domain, NSURLErrorDomain)
        XCTAssertEqual(errors.first?.code, NSURLErrorTimedOut)
        XCTAssertEqual(repositories.map { $0.id }, Array(1...101))
    }

    func testIgnoresRepeatedTriggersWhileARequestIsRunning() {
        let response = PublishSubject<[GitHubRepository]>()
        var requestedPages = [Int]()
        var errors = [NSError]()
        var loadingStates = [Bool]()
        let list = makeList { request in
            requestedPages.append(request.page)
            return response.asObservable()
        }
        list.outputs.error.subscribe(onNext: { errors.append($0) }).disposed(by: disposeBag)
        list.outputs.isLoading.subscribe(onNext: { loadingStates.append($0) }).disposed(by: disposeBag)

        waitForLoadingToStart(list.outputs.isLoading) {
            list.inputs.fetchTrigger.onNext(())
        }
        assertIgnoresTriggers(list.outputs.isLoading) {
            list.inputs.fetchTrigger.onNext(())
            list.inputs.reachedBottomTrigger.onNext(())
        }
        XCTAssertEqual(loadingStates.last, true)
        waitForRequest(list.outputs.isLoading, result: list.outputs.gitHubRepositories.skip(1)) {
            response.onNext([])
            response.onCompleted()
        }

        XCTAssertEqual(requestedPages, [1])
        XCTAssertTrue(errors.isEmpty)
        XCTAssertEqual(loadingStates.last, false)
    }

    func testStopsAtGitHubsThousandResultLimit() {
        var requestedPages = [Int]()
        var repositories = [GitHubRepository]()
        let list = makeList { request in
            requestedPages.append(request.page)
            return .just(self.makeRepositories(startingAt: (request.page - 1) * 100 + 1, count: 100))
        }
        list.outputs.gitHubRepositories.asObservable()
            .subscribe(onNext: { repositories = $0 })
            .disposed(by: disposeBag)

        for _ in 0..<10 { loadNextPage(list) }
        assertIgnoresTriggers(list.outputs.isLoading) {
            list.inputs.reachedBottomTrigger.onNext(())
            list.inputs.reachedBottomTrigger.onNext(())
        }

        XCTAssertEqual(requestedPages, Array(1...10))
        XCTAssertEqual(repositories.count, 1000)
    }

    private func loadNextPage(_ list: ListViewModel) {
        waitForRequest(list.outputs.isLoading, result: list.outputs.gitHubRepositories.skip(1)) {
            list.inputs.reachedBottomTrigger.onNext(())
        }
    }

    private func waitForRequest<Result>(_ loading: Observable<Bool>,
                                        result: Observable<Result>,
                                        action: () -> Void) {
        // MainScheduler can defer nested work even when the trigger is on main.
        // Wait for both delivery and completion; their relative order is irrelevant.
        let delivered = expectation(description: "Search result or error delivered")
        let finished = expectation(description: "Search finished")
        let resultSubscription = result.take(1)
            .subscribe(onNext: { _ in delivered.fulfill() })
        let loadingSubscription = loading
            .skipWhile { !$0 }
            .filter { !$0 }
            .take(1)
            .subscribe(onNext: { _ in finished.fulfill() })
        defer {
            resultSubscription.dispose()
            loadingSubscription.dispose()
        }

        action()
        wait(for: [delivered, finished], timeout: 5)
    }

    private func waitForLoadingToStart(_ loading: Observable<Bool>, action: () -> Void) {
        let started = expectation(description: "Search started")
        let subscription = loading.filter { $0 }.take(1)
            .subscribe(onNext: { _ in started.fulfill() })
        defer { subscription.dispose() }

        action()
        wait(for: [started], timeout: 5)
    }

    private func assertIgnoresTriggers(_ loading: Observable<Bool>, action: () -> Void) {
        let unexpected = expectation(description: "No additional search starts")
        unexpected.isInverted = true
        let subscription = loading.skip(1).filter { $0 }.take(1)
            .subscribe(onNext: { _ in unexpected.fulfill() })
        defer { subscription.dispose() }

        action()
        wait(for: [unexpected], timeout: 1)
    }

    private func makeList(search: @escaping (GitHubApi.SearchRequest) -> Observable<[GitHubRepository]>) -> ListViewModel {
        return ListViewModel(language: "Swift", search: search)
    }

    private func makeRepositories(startingAt firstID: Int, count: Int) -> [GitHubRepository] {
        return (firstID..<(firstID + count)).map { id in
            GitHubRepository(id: id,
                             fullName: "owner/repository-\(id)",
                             description: nil,
                             stargazersCount: id,
                             url: URL(string: "https://github.com/owner/repository-\(id)")!)
        }
    }
}
