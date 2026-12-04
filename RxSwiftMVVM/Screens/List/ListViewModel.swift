//
//  ListViewModel.swift
//  RxSwiftMVVM
//
//  Created by Tsubasa Hayashi on 2019/04/29.
//  Copyright © 2019 Tsubasa Hayashi. All rights reserved.
//

import UIKit
import RxCocoa
import RxSwift
import Action
import APIKit

protocol ListViewModelInputs {
    var fetchTrigger: PublishSubject<Void> { get }
    var reachedBottomTrigger: PublishSubject<Void> { get }
}

protocol ListViewModelOutputs {
    var navigationBarTitle: Observable<String> { get }
    var gitHubRepositories: Observable<[GitHubRepository]> { get }
    var isLoading: Observable<Bool> { get }
    var error: Observable<NSError> { get }
}

protocol ListViewModelType {
    var inputs: ListViewModelInputs { get }
    var outputs: ListViewModelOutputs { get }
}

final class ListViewModel: ListViewModelType, ListViewModelInputs, ListViewModelOutputs {

    var inputs: ListViewModelInputs { return self }
    var outputs: ListViewModelOutputs { return self }

    // MARK: - Inputs
    let fetchTrigger = PublishSubject<Void>()
    let reachedBottomTrigger = PublishSubject<Void>()
    private let page = BehaviorRelay<Int>(value: 1)

    // MARK: - Outputs
    let navigationBarTitle: Observable<String>
    let gitHubRepositories: Observable<[GitHubRepository]>
    let isLoading: Observable<Bool>
    let error: Observable<NSError>

    private let searchAction: Action<Int, [GitHubRepository]>
    private let disposeBag = DisposeBag()

    init(language: String,
         search: @escaping (GitHubApi.SearchRequest) -> Observable<[GitHubRepository]> = {
             Session.shared.rx.response($0)
         }) {
        let hasMorePages = BehaviorRelay<Bool>(value: true)
        self.navigationBarTitle = Observable.just("\(language) Repositories")
        self.searchAction = Action(enabledIf: hasMorePages.asObservable()) { page in
            return search(GitHubApi.SearchRequest(language: language, page: page))
                .observeOn(MainScheduler.instance)
        }
        let response = BehaviorRelay<[GitHubRepository]>(value: [])
        self.gitHubRepositories = response.asObservable()

        self.isLoading = searchAction.executing.distinctUntilChanged()
        self.error = searchAction.errors.flatMap { actionError -> Observable<NSError> in
            guard case .underlyingError(let error) = actionError else { return .empty() }
            if let sessionError = error as? SessionTaskError {
                switch sessionError {
                case .connectionError(let underlying), .requestError(let underlying), .responseError(let underlying):
                    return .just(underlying as NSError)
                }
            }
            return .just(error as NSError)
        }

        searchAction.elements
            .subscribe(onNext: { [weak self] repositories in
                guard let self = self else { return }

                // Star rankings can change between pages; keep each repository once.
                var ids = Set(response.value.map { $0.id })
                let newRepositories = repositories.filter { ids.insert($0.id).inserted }
                let nextPage = self.page.value + 1
                self.page.accept(nextPage)
                hasMorePages.accept(repositories.count == GitHubApi.SearchRequest.pageSize
                    && nextPage <= GitHubApi.SearchRequest.maximumPage)
                response.accept(response.value + newRepositories)
            })
            .disposed(by: disposeBag)

        Observable.merge(fetchTrigger, reachedBottomTrigger)
            .observeOn(MainScheduler.instance)
            .withLatestFrom(searchAction.enabled)
            .filter { $0 }
            .withLatestFrom(page)
            .bind(to: searchAction.inputs)
            .disposed(by: disposeBag)
    }

}

