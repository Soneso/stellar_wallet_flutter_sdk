## [1.1.12] - 23.Dec.2026.
- deprecate the wallet SDK. It will no longer be maintained after 2027-01-01, and no further releases are planned. Use `stellar_flutter_sdk`, on which it is built.
- update to `stellar_flutter_sdk` 3.15.0; the minimum of Dart 3.8 and Flutter 3.32 is unchanged. The wallet behaves as in 1.1.11. `stellar_flutter_sdk` 3.15.0 changes its smart accounts and `SorobanServer.getContractData`; an app that uses them directly follows the SDK's [migration guide](https://github.com/Soneso/stellar_flutter_sdk/blob/3.15.0/documentation/migration/3.15.0.md).

## [1.1.11] - 11.Dec.2026.
- update to `stellar_flutter_sdk` 3.14.0; the minimum of Dart 3.8 and Flutter 3.32 is unchanged. Code that reads Horizon through the SDK objects that `AccountService.getInfo`, `AccountService.loadRecentTransactions`, `Stellar.server` and `TransactionSubmitFailedException.response` give meets the changes of 3.14.0: nullable members such as `Balance.asset`, new response and error members, and corrected decoding
- `Stellar.submitTransaction`, for transactions and fee bump transactions, `submitWithFeeIncrease` and `submitWithFeeIncreaseAndSignerFunction` throw `TransactionSubmitFailedException` when Horizon rejects a submission with `extras` that lack `result_xdr` or `envelope_xdr`, as for an envelope it cannot decode; its `response` holds Horizon's `title` and `detail`. In 1.1.10 with `stellar_flutter_sdk` 3.13.0 they threw a `TypeError` for such a response, which `on Exception catch` does not catch
- the wallet exceptions read as their type name and message, such as `ValidationException: Account does not exist`, and as the type name alone for an empty message. In 1.1.10 they read as `Instance of` and the type name, such as `Instance of 'ValidationException'`. `DomainSignerUnexpectedResponseException` keeps its text

## [1.1.10] - 27.Nov.2026.
- update to `stellar_flutter_sdk` 3.13.0; the minimum of Dart 3.8 and Flutter 3.32 is unchanged
- `TxBuilder.build()` and `SponsoringBuilder.build()` throw `ValidationException` with the reason of `stellar_flutter_sdk` when the SDK refuses to build or encode the transaction. The SDK refuses, for example, more than 100 operations, a data value over 64 bytes, an amount that is not decimal, and offer id text that is not plain decimal, such as `+16`. A refused build leaves the source account's sequence number unchanged. `TxBuilder.sponsoring` throws it for such a value in its block, and `Stellar.makeFeeBump` for such a value in the inner transaction. In 1.1.9 `build()` returned such a transaction and incremented the sequence number, and `+16` encoded as offer id 16. For a transaction without operations `build()` threw a plain `Exception`, and so did `makeFeeBump` for an amount that is not decimal
- `TxBuilder.addAccountSigner`, `SponsoringBuilder.addAccountSigner`, and `Recovery.createRecoverableWallet` put a signer weight over 255 into the operation as given. They throw `RangeError` for a weight outside 0 to 4294967295, and `Stellar.decodeTransaction` keeps a weight over 255 as read. In 1.1.9 only the low 8 bits of the weight were kept, so 256 became 0, which removes the signer
- `Stellar.decodeTransaction` keeps a V0 envelope as V0, offer and liquidity pool deposit prices not in lowest terms, a `PRECOND_V2` precondition, and the signatures of a fee bump envelope. `Stellar.submitTransaction` and `Sep7Tx.forTransaction` write them back unchanged. An envelope with an inflation operation decodes. In 1.1.9 these were written back changed or without the fee bump signatures, and an inflation envelope threw `Exception`
- `Stellar.decodeTransaction` throws `RangeError` for a value over its XDR maximum, such as 101 operations or a data value over 64 bytes. It throws `Exception` for input that ends inside padding, an optional-value flag other than 0 or 1, or bytes after the envelope. It throws `FormatException` for a liquidity pool share whose fee is not 30 and for an asset code byte over 0x7F. An allow trust operation with an `authorize` value outside 0 to 2, or with a 12-character-type code shorter than 5 characters, throws `FormatException` too. The SEP-7 methods treat such a URI as invalid. In 1.1.9 these envelopes decoded, and some were written back with other values
- a text memo, a contract string, a contract symbol, or a function name keeps its bytes in `Stellar.decodeTransaction` when they are not valid UTF-8 or start with a byte order mark. The SEP-7 methods accept a `tx` URI with such bytes. `AccountService.loadRecentTransactions` reads a text memo from Horizon's `memo_bytes` when Horizon sends that field, and from `memo` otherwise. For a challenge whose text memo is not valid UTF-8, `Sep10.authenticate` throws `AnchorAuthException` with the cause `ChallengeValidationErrorInvalidMemoType`, as for any text memo. In 1.1.9 decoding threw `FormatException` for such bytes and dropped a leading byte order mark. That `FormatException` made the SEP-7 methods treat the URI as invalid and was the cause of the `AnchorAuthException`. `loadRecentTransactions` read the `memo` field and threw `MemoTooLongException` for text over 28 bytes
- the `Network` that `Sep7.getNetwork` returns for a `network_passphrase` parameter equals the `Network` with that passphrase, such as `Network.TESTNET`, and has its hash code. In 1.1.9 it equaled only itself

## [1.1.9] - 15.Nov.2026.
- update to `stellar_flutter_sdk` 3.11.0; the minimum of Dart 3.8 and Flutter 3.32 is unchanged
- `AccountService.getInfo`, `accountExists`, `loadRecentPayments`, `loadRecentTransactions` and the path methods of `Stellar` throw `ArgumentError` without a Horizon request for an address or asset issuer starting with `S` or `s`. In 1.1.8 the wallet sent such a value, which may be a secret seed, to Horizon
- for a `stellar.toml` field, section, or list element of the wrong type, the `TomlNotFoundException` of `Anchor` and `Recovery.sep10Auth` names the field and the type found. So does the `AnchorAuthException` of `Sep10.authenticate` with a client domain, which carries the `FormatException` as its cause, and `Sep7.verifySignature` returns false for such an origin domain. In 1.1.8 these messages were the text of a Dart `TypeError` or `NoSuchMethodError`, the `AnchorAuthException` had no cause, and `Sep7.verifySignature` threw that error
- the error for an invalid `TxBuilder` payment amount or trust limit, or `SponsoringBuilder` offer price or offer id, shows a possible secret seed as `a secret seed (S...)`. In 1.1.8 the message showed the value

## [1.1.8] - 25.Oct.2026.
- update to `stellar_flutter_sdk` 3.10.0; the minimum of Dart 3.8 and Flutter 3.32 is unchanged
- the wallet accepts the memo id 0. `Stellar.decodeTransaction` decodes an envelope with this memo, and `AccountService.loadRecentTransactions` returns a page that holds a transaction with it. The SEP-7 methods accept a `tx` link with such an envelope and a `pay` link with `memo=0` and `memo_type=MEMO_ID`. `Sep10.authenticate` completes with `memoId: 0`. In 1.1.7 `Stellar.decodeTransaction` and `AccountService.loadRecentTransactions` threw `Exception`, the SEP-7 methods treated these URIs as invalid, and `Sep10.authenticate` threw `AnchorAuthException`
- `Stellar.decodeTransaction` throws `Exception` for an envelope that nests a recursive XDR type, such as a claim predicate or a contract value, deeper than 500 levels. The SEP-7 methods treat such a URI as invalid. Envelopes that the network accepts stay within this bound. In 1.1.7 such an envelope decoded and the SEP-7 methods accepted it, and one nested deeper than the call stack allows made `Stellar.decodeTransaction` throw `StackOverflowError`
- SEP-7: when the `xdr` envelope of a URI fails to decode, the reason of `Sep7.isValidSep7Uri` and the message of `Sep7InvalidUri` read "The provided 'xdr' parameter is not a valid transaction envelope". In 1.1.7 they also named the `RangeError` or `ArgumentError` that the decoder threw
- in a web release build, which minifies type names, `AccountService.loadRecentPayments`, `AccountService.loadRecentTransactions` and the strict send and strict receive path methods of `Stellar` return the Horizon records. In 1.1.7 they threw on the first access to the result page
- `Sep7.addSignature` throws `ArgumentError` for a URI that already has a `signature` parameter, in any position. In 1.1.7 a URI whose first query parameter was `signature` was signed a second time

## [1.1.7] - 16.Oct.2026.
- update to `stellar_flutter_sdk` 3.9.0; the minimum of Dart 3.8 and Flutter 3.32 is unchanged
- `Stellar.decodeTransaction` and the SEP-7 methods validate the order of the two credit assets of a liquidity pool share as stellar-core does: by type, then code, then the issuers' raw 32-byte public key bytes. A change trust operation for such a pool decodes in that order. The reversed pair throws `Exception` from `Stellar.decodeTransaction`, and `Sep7.isValidSep7Uri`, `Sep7.parseSep7Uri`, `Sep7.addSignature` and `Sep7.verifySignature` treat the URI as invalid. Pool shares whose issuers sort the same way as `G...` text and as key bytes decode as before. In 1.1.6 the issuers compared by their `G...` text, so some pool shares decoded only in the reversed order
- `Stellar.decodeTransaction` and the SEP-7 methods decode a muxed contract address (`W...`, CAP-0084) in a transaction envelope; in 1.1.6 such an envelope threw `Exception` and the SEP-7 URI was invalid
- `stellar_flutter_sdk` 3.9.0 allows `toml` 0.18. When an app resolves it, a `stellar.toml` in TOML 1.1.0 syntax, such as an inline table that spans lines or ends with a comma, loads through `Anchor.sep1`, `Anchor.getInfo` and `Recovery.sep10Auth`; with `toml` 0.17 it fails with `TomlNotFoundException`
- `Wallet.versionNumber` reports `1.1.7`; 1.1.4 to 1.1.6 reported `1.1.3`

## [1.1.6] - 01.Oct.2026.
- update to `stellar_flutter_sdk` 3.8.0
- requires Dart 3.8 and Flutter 3.32 or later, the minimum of `stellar_flutter_sdk` 3.8.0; the package now declares these constraints in `pubspec.yaml`
- SEP-29: `Stellar.submitTransaction`, `submitWithFeeIncrease` and `submitWithFeeIncreaseAndSignerFunction` now run the memo-required check of `stellar_flutter_sdk` before submitting. A transaction without a memo that pays, path-pays or merges into an account whose `config.memo_required` data entry is `1` throws `AccountRequiresMemoException` and is not submitted
- SEP-29: for a memo-less transaction, the check makes up to one Horizon lookup per distinct non-muxed payment, path-payment or account-merge destination, in operation order, stopping on the first memo requirement or lookup failure. A 404 is skipped. Other failures propagate without posting: `ErrorResponse` for an HTTP error, `TooManyRequestsException` for a rate limit, `http.ClientException` for a transport failure, or a decoding error such as `FormatException` or `TypeError` for a malformed account response. `TypeError` is not caught by `on Exception catch`. To submit without the check, call `submitTransaction` or `submitFeeBumpTransaction` of `stellar.server` with `skipMemoRequiredCheck: true`. These return the `SubmitTransactionResponse` directly, without the wallet's `TransactionSubmitFailedException` mapping and timeout retry
- `Stellar.decodeTransaction` refuses malformed envelopes with defined errors: a negative array count throws `RangeError`, a zero price denominator in an offer or liquidity pool deposit operation throws `ArgumentError`, and a union discriminant without an arm throws `Exception`. Some of these envelopes previously decoded into a wrong transaction. `RangeError` and `ArgumentError` are not caught by `on Exception catch`
- SEP-7: a malformed `xdr` envelope is reported as invalid by `Sep7.isValidSep7Uri`, rejected with `Sep7InvalidUri` by `Sep7.parseSep7Uri` and `Sep7.addSignature`, and makes `Sep7.verifySignature` return false. When `stellar_flutter_sdk` throws an `Error` while decoding the envelope, the reason names it. In 1.1.5 some of these envelopes were accepted, such as a negative signatures count, a zero price denominator or a union discriminant without an arm, and others let a `RangeError` escape
- SEP-7: when SDK validation reports a URI as invalid, `Sep7.addSignature` throws `Sep7InvalidUri` with the validation reason; 1.1.5 threw `ArgumentError`. Malformed-envelope cases that previously escaped as `Error` or were accepted are described above
- SEP-7: `Sep7.isValidSep7Uri` reports a URI whose query is not valid percent-encoded UTF-8 as invalid, and `Sep7.parseSep7Uri` rejects it with `Sep7InvalidUri`; 1.1.5 threw `FormatException`
- the `price` of a manage offer or passive offer operation from `Stellar.decodeTransaction`, and the `minPrice` and `maxPrice` of a liquidity pool deposit, is the decimal expansion of the XDR fraction, truncated after 20 fraction digits and never in exponent notation: 1/10000000 reads `0.0000001` and 1/3 reads `0.33333333333333333333`. In 1.1.5 they read `1e-7` and `0.3333333333333333`, and a decoded transaction with a price in exponent notation could not be encoded again
- when the wallet signs or serializes offer and liquidity-pool-deposit operations, decimal prices are converted with exact integer arithmetic. For example, `0.99999999` encodes as `99999999/100000000`; in 1.1.5 it encoded as `1799999971/1799999989`. The accepted decimal syntax is unchanged; values at the int32 limits are evaluated at their exact decimal value
- SEP-10: a challenge that fails to decode is still reported as `AnchorAuthException`, with the new decoder message of `stellar_flutter_sdk`

## [1.1.5] - 15.Sep.2026.
- update to stellar_flutter_sdk 3.7.0
- a payment amount, path payment amount, trustline limit, or create-account starting balance outside the int64 stroop range (-922337203685.4775808 to 922337203685.4775807) now throws an `Exception` when the transaction is signed or serialized; such an amount previously went on the wire with only its low 64 bits kept (fixed in stellar_flutter_sdk)

## [1.1.4] - 25.Aug.2026.
- update to stellar_flutter_sdk 3.6.0, which supports Protocol 28 (Horizon v28.0.0)
- SEP-10: authentication now rejects challenge transactions whose first operation does not carry a 64-byte base64 encoding of a 48-byte nonce, and challenges without finite time bounds, as required by the spec (validated by stellar_flutter_sdk)
- SEP-6: the fee request sends the amount as a plain decimal; amounts below 1e-6 previously went out in exponential notation (fixed in stellar_flutter_sdk)

## [1.1.3] - 24.Jun.2026.
- update to stellar_flutter_sdk 3.2.0
- watcher: add the WatchCompleted event, emitted when the watched transaction(s) reach a terminal status (behavior change for watcher consumers)
- watcher: ExceptionHandlerExit now signals only that the retry handler gave up after repeated errors
- watcher: watchAsset no longer ends on an empty poll
- a configured ApplicationConfiguration.defaultClient is now also used for Horizon requests
- SEP-6: fix withdraw extraInfo and deposit maxAmount mapping; getTransactionBy now requires at least one identifier
- SEP-24: fix deposit asset lookup, which previously consulted the withdraw asset list
- SEP-38: fix price() not forwarding buyDeliveryMethod
- SEP-12: fix get() not forwarding lang
- SEP-7: parseSep7Uri now forwards the http client and request headers; unsupported operation types raise Sep7UriTypeNotSupported
- SEP-10: AuthToken now raises a ValidationException for a JWT missing the iss or sub claim instead of a raw type error
- AssetId.fromAsset now raises UnsupportedError for liquidity pool share assets
- TransactionStatus.fromString now maps the no_market status
- fix the TransactionSubmitFailedException message to separate the operation result codes
- path finding now surfaces request errors instead of returning an empty list
- loadRecentPayments and loadRecentTransactions now reject a non-positive limit
- add unit and integration test suites with CI and code coverage reporting

## [1.1.2] - 28.Apr.2026.
- update to stellar_flutter_sdk 3.0.5
- bump flutter_lints to 6.0
- clean up lib/ analyzer warnings (explicit return types, doc comments, logger usage)

## [1.1.1] - 10.Mar.2026.
- update to stellar_flutter_sdk 3.0.4
- SEP-24: make moreInfoUrl nullable
- SEP-30: make RecoverableIdentity role nullable

## [1.1.0] - 04.Feb.2026.
- add web platform support
- update to stellar_flutter_sdk 3.0.1

## [1.0.7] - 12.Sep.2025.
- update to use the new version 2.1.4 of the horizon flutter sdk

## [1.0.6] - 01.Sep.2025.
- update to use the new version 2.1.3 of the horizon flutter sdk

## [1.0.5] - 11.Aug.2025.
- update to use the new version 2.1.2 of the horizon flutter sdk

## [1.0.4] - 19.Jul.2025.
- update to use the new version 2.1.0 of the horizon flutter sdk (protocol 23 support)

## [1.0.3] - 26.Mai.2025.
- update to use the new version 2.0.0 of the horizon flutter sdk
- sep-7: allow null values for different parameters
- improve tests

## [1.0.2] - 26.Nov.2024.
- include the changes from 1.0.2-beta
- update to use the new version 1.9.1 of the horizon flutter sdk

## [1.0.2-beta] - 04.Nov.2024.
- support for protocol 22-rc3

## [1.0.1-beta] - 29.Oct.2024.
- prepare for protocol 22 upgrade

## [1.0.0] - 06.Oct.2024.
- add sep-7 support
- update to use the new version 1.8.8 of the base flutter sdk

## [0.3.6] - 18.Sep.2024.
- extend transaction building by adding: accountMerge, pathPay and swap
- extend stellar, add fundTestNetAccount
- update to use the new version 1.8.7 of the base flutter sdk

## [0.3.5] - 19.Aug.2024.
- update to use the new version 1.8.6 of the core flutter sdk
- SEP-06: allow extra fields to be added in the deposit and withdrawal requests.
- SEP-06: add the new userActionRequired field to the transaction response object.
- SEP-06: add fee endpoint.
- SEP-24: add the new userActionRequired field to the transaction response object.
- SEP-12: null safety improvements.

## [0.3.4] - 25.July.2024.
- update to use the new version 1.8.4 of the core flutter sdk
- extend sep-12 support: get customer information by different parameters

## [0.3.3] - 16.July.2024.
- update to use the new version 1.8.3 of the core flutter sdk

## [0.3.2] - 1.July.2024.
- update to use the new version 1.8.2 of the core flutter sdk
- add account service utility methods loadRecentPayments and loadRecentTransactions

## [0.3.1] - 14.June.2024.
- add support for path payments

## [0.3.0] - 24.Apr.2024.
- add programmatic deposit and withdrawal (sep-6)

## [0.2.0] - 02.Feb.2024.
- add quotes service (sep-38)

## [0.1.0] - 17.Jan.2024.
- add stellar functionality for typical wallet flows
- extend examples
- extend tests
- extend docs

## [0.0.3] - 21.Dec.2023.
- add recovery service (sep-30)

## [0.0.2] - 30.Oct.2023.
- add full example app with sep-24 example
- allow null amount values for sep-24 transaction amounts

## [0.0.1] - 31.Aug.2023.
- anchor handling
