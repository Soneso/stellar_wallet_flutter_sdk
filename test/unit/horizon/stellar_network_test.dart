// Copyright 2024 The Stellar Wallet Flutter SDK Authors. All rights reserved.
// Use of this source code is governed by a license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stellar_flutter_sdk/stellar_flutter_sdk.dart' as flutter_sdk;
import 'package:stellar_wallet_flutter_sdk/stellar_wallet_flutter_sdk.dart';

void main() {
  // Fixed, well-known account ids so assertions on source/destination are exact.
  const sourceAccountId =
      "GBWMCCC3NHSKLAOJDBKKYW7SSH2PFTTNVFKWSGLWGDLEBKLOVP5JLBBP";
  const destinationAccountId =
      "GCIBUCGPOHWMMMFPFTDWBSVHQRT4DIBJ7AD6BZJYDITBK2LCVBYW7HUQ";
  const feeAccountId =
      "GA6UIXXPEWYFILNUIWAC37Y4QPEZMQVDJHDKVWFZJ2KCWUBIU5IXZNDA";
  const issuerAccountId =
      "GCZJM35NKGVK47BB4SPBDV25477PZYIYPVVG453LPYFNXLS3FGHDXOCM";
  const intermediateIssuerId =
      "GAOO3LWBC4XF6VWRP5ESJ6IBHAISVJMSBTALHOQM2EZG7Q477UWA6L7U";

  // The result_xdr below decodes to txSUCCESS (a single successful payment op).
  // Verified via the stellar XDR codec: tx_success / op_inner / payment success.
  const successResultXdr = "AAAAAAAAAGQAAAAAAAAAAQAAAAAAAAABAAAAAAAAAAA=";
  // The result_xdr below decodes to txFAILED (a single payment op with
  // no_destination). Verified via the stellar XDR codec.
  const failedResultXdr = "AAAAAAAAAGT/////AAAAAQAAAAAAAAAB////+wAAAAA=";

  // Builds an AccountResponse JSON for the given account id and string
  // sequence, with the given account data entries (values base64 encoded).
  String accountJson(String accountId, String sequence,
      {Map<String, String> data = const {}}) {
    final map = {
      '_links': {
        'self': {
          'href': 'https://horizon-testnet.stellar.org/accounts/$accountId'
        },
        'transactions': {
          'href':
              'https://horizon-testnet.stellar.org/accounts/$accountId/transactions{?cursor,limit,order}',
          'templated': true
        },
        'operations': {
          'href':
              'https://horizon-testnet.stellar.org/accounts/$accountId/operations{?cursor,limit,order}',
          'templated': true
        },
        'payments': {
          'href':
              'https://horizon-testnet.stellar.org/accounts/$accountId/payments{?cursor,limit,order}',
          'templated': true
        },
        'effects': {
          'href':
              'https://horizon-testnet.stellar.org/accounts/$accountId/effects{?cursor,limit,order}',
          'templated': true
        },
        'offers': {
          'href':
              'https://horizon-testnet.stellar.org/accounts/$accountId/offers{?cursor,limit,order}',
          'templated': true
        },
        'trades': {
          'href':
              'https://horizon-testnet.stellar.org/accounts/$accountId/trades{?cursor,limit,order}',
          'templated': true
        },
        'data': {
          'href':
              'https://horizon-testnet.stellar.org/accounts/$accountId/data/{key}',
          'templated': true
        }
      },
      'id': accountId,
      'account_id': accountId,
      'sequence': sequence,
      'subentry_count': 0,
      'last_modified_ledger': 12345,
      'last_modified_time': '2024-01-01T00:00:00Z',
      'thresholds': {
        'low_threshold': 0,
        'med_threshold': 0,
        'high_threshold': 0
      },
      'flags': {
        'auth_required': false,
        'auth_revocable': false,
        'auth_immutable': false,
        'auth_clawback_enabled': false
      },
      'balances': [
        {
          'balance': '1000.0000000',
          'buying_liabilities': '0.0000000',
          'selling_liabilities': '0.0000000',
          'asset_type': 'native'
        }
      ],
      'signers': [
        {
          'weight': 1,
          'key': accountId,
          'type': 'ed25519_public_key'
        }
      ],
      'data': data,
      'num_sponsoring': 0,
      'num_sponsored': 0,
      'paging_token': accountId
    };
    return json.encode(map);
  }

  // Builds a /paths page JSON with a single path record.
  String pathsPageJson(Map<String, dynamic> record) {
    final map = {
      '_embedded': {
        'records': [record]
      }
    };
    return json.encode(map);
  }

  // Builds a Wallet whose Horizon traffic is routed through [mock].
  Wallet walletWith(http.Client mock) {
    return Wallet(StellarConfiguration.testNet,
        applicationConfiguration:
            ApplicationConfiguration(defaultClient: mock));
  }

  // A mock that fails every request; used to prove path-finding swallows errors.
  http.Client failingClient() =>
      MockClient((request) async => http.Response("server error", 500));

  group('Stellar decodeTransaction', () {
    test('round-trips a payment transaction through XDR', () {
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(10));
      var built = TxBuilder(account)
          .transfer(destinationAccountId, NativeAssetId(), "12.5")
          .build();
      var base64 = built.toEnvelopeXdrBase64();

      var stellar = Wallet.testNet.stellar();
      var decoded = stellar.decodeTransaction(base64);

      expect(decoded, isA<flutter_sdk.Transaction>());
      var tx = decoded as flutter_sdk.Transaction;
      expect(tx.sourceAccount.ed25519AccountId, sourceAccountId);
      // build increments the sequence (10 -> 11).
      expect(tx.sequenceNumber, BigInt.from(11));
      expect(tx.operations.length, 1);
      var op = tx.operations.first as flutter_sdk.PaymentOperation;
      expect(op.destination.ed25519AccountId, destinationAccountId);
      expect(op.amount, "12.5");
    });

    test('preserves a large amount across the round-trip', () {
      const maxAmount = "922337203685.4775807";
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(1));
      var usd = IssuedAssetId(code: "USD", issuer: issuerAccountId);
      var built =
          TxBuilder(account).transfer(destinationAccountId, usd, maxAmount).build();

      var decoded = Wallet.testNet
          .stellar()
          .decodeTransaction(built.toEnvelopeXdrBase64()) as flutter_sdk.Transaction;
      var op = decoded.operations.first as flutter_sdk.PaymentOperation;
      expect(op.amount, maxAmount);
    });

    // Two USD assets whose issuers first differ at '2' and 'H'. stellar-core
    // orders the assets of a pool share by the issuers' raw public key bytes,
    // so the asset of usdIssuerH is assetA and the asset of usdIssuer2 is
    // assetB.
    const usdIssuerH =
        "GDHXVH2CWS5EZLHKSHQXPLVWVJUNNXGLA2RBQQFS3LMMQIXD437QEIRQ";
    const usdIssuer2 =
        "GD2VSLB7BPYNKQIF2P632VIVMVXPMU2B5RJU2WO4GATAJRSIDC24ZDUO";

    // An envelope with one change trust operation for the pool share of the
    // USD assets of [issuerA] and [issuerB], in that order. The pool is set at
    // XDR level because the SDK refuses to build a pool share whose assets
    // are out of order.
    String poolShareTrustEnvelope(String issuerA, String issuerB) {
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(1));
      var envelope = TxBuilder(account)
          .addAssetSupport(IssuedAssetId(code: "USD", issuer: issuerA))
          .build()
          .toEnvelopeXdr();
      var pool = flutter_sdk.XdrLiquidityPoolParameters(
          flutter_sdk.XdrLiquidityPoolType.LIQUIDITY_POOL_CONSTANT_PRODUCT)
        ..constantProduct =
            flutter_sdk.XdrLiquidityPoolConstantProductParameters(
                flutter_sdk.Asset.createNonNativeAsset("USD", issuerA).toXdr(),
                flutter_sdk.Asset.createNonNativeAsset("USD", issuerB).toXdr(),
                flutter_sdk.XdrInt32(flutter_sdk
                    .StellarProtocolConstants.LIQUIDITY_POOL_FEE_V18));
      envelope.v1!.tx.operations.single.body.changeTrustOp!.line =
          flutter_sdk.XdrChangeTrustAsset(
              flutter_sdk.XdrAssetType.ASSET_TYPE_POOL_SHARE)
            ..liquidityPool = pool;
      return envelope.toEnvelopeXdrBase64();
    }

    test('decodes a pool share change trust in stellar-core order', () {
      var decoded = Wallet.testNet
          .stellar()
          .decodeTransaction(poolShareTrustEnvelope(usdIssuerH, usdIssuer2))
          as flutter_sdk.Transaction;

      var op = decoded.operations.single as flutter_sdk.ChangeTrustOperation;
      var poolShare = op.asset as flutter_sdk.AssetTypePoolShare;
      var assetA = poolShare.assetA as flutter_sdk.AssetTypeCreditAlphaNum4;
      var assetB = poolShare.assetB as flutter_sdk.AssetTypeCreditAlphaNum4;
      expect(assetA.code, "USD");
      expect(assetA.issuerId, usdIssuerH);
      expect(assetB.code, "USD");
      expect(assetB.issuerId, usdIssuer2);
    });

    test('throws for a pool share change trust in reversed order', () {
      var envelope = poolShareTrustEnvelope(usdIssuer2, usdIssuerH);
      expect(
        () => Wallet.testNet.stellar().decodeTransaction(envelope),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message',
            contains('Assets are in wrong order'))),
      );
    });

    test('decodes a transaction with the memo id 0', () {
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(1));
      var envelope = TxBuilder(account)
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build()
          .toEnvelopeXdr();
      envelope.v1!.tx.memo =
          flutter_sdk.XdrMemo(flutter_sdk.XdrMemoType.MEMO_ID)
            ..id = flutter_sdk.XdrUint64(BigInt.zero);

      var decoded = Wallet.testNet
          .stellar()
          .decodeTransaction(envelope.toEnvelopeXdrBase64()) as flutter_sdk.Transaction;
      expect(
          decoded.memo,
          isA<flutter_sdk.MemoId>()
              .having((memo) => memo.getId(), 'id', BigInt.zero));
    });

    // An envelope with one create claimable balance operation whose claimant
    // predicate is a chain of [levels] predicates: not predicates around one
    // unconditional predicate.
    String predicateChainEnvelope(int levels) {
      var predicate = flutter_sdk.XdrClaimPredicate(
          flutter_sdk.XdrClaimPredicateType.CLAIM_PREDICATE_UNCONDITIONAL);
      for (var i = 1; i < levels; i++) {
        predicate = flutter_sdk.XdrClaimPredicate(
            flutter_sdk.XdrClaimPredicateType.CLAIM_PREDICATE_NOT)
          ..notPredicate = predicate;
      }
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(1));
      return flutter_sdk.TransactionBuilder(account)
          .addOperation(flutter_sdk.CreateClaimableBalanceOperationBuilder(
                  [flutter_sdk.Claimant(destinationAccountId, predicate)],
                  flutter_sdk.Asset.NATIVE,
                  "1")
              .build())
          .build()
          .toEnvelopeXdrBase64();
    }

    test('decodes a predicate chain of 500 levels and refuses 501 levels', () {
      var decoded = Wallet.testNet
          .stellar()
          .decodeTransaction(predicateChainEnvelope(500)) as flutter_sdk.Transaction;
      var op = decoded.operations.single
          as flutter_sdk.CreateClaimableBalanceOperation;
      var predicate = op.claimants.single.predicate;
      var levels = 1;
      while (predicate.discriminant ==
          flutter_sdk.XdrClaimPredicateType.CLAIM_PREDICATE_NOT) {
        predicate = predicate.notPredicate!;
        levels++;
      }
      expect(predicate.discriminant,
          flutter_sdk.XdrClaimPredicateType.CLAIM_PREDICATE_UNCONDITIONAL);
      expect(levels, 500);

      var tooDeep = predicateChainEnvelope(501);
      expect(
        () => Wallet.testNet.stellar().decodeTransaction(tooDeep),
        throwsA(isA<Exception>().having((e) => e.toString(), 'message',
            contains('XDR decode depth limit exceeded (500)'))),
      );
      var result = Sep7.isValidSep7Uri(
          'web+stellar:tx?xdr=${Uri.encodeComponent(tooDeep)}');
      expect(result.result, isFalse);
      expect(result.reason,
          "The provided 'xdr' parameter is not a valid transaction envelope");
    });
  });

  group('Stellar sign', () {
    test('appends a signature valid for the keypair on the testnet hash', () {
      var signer = SigningKeyPair.random();
      var account =
          flutter_sdk.Account(signer.address, BigInt.from(5));
      var tx = TxBuilder(account)
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();
      expect(tx.signatures, isEmpty);

      Wallet.testNet.stellar().sign(tx, signer);

      expect(tx.signatures.length, 1);
      var hash = tx.hash(flutter_sdk.Network.TESTNET);
      var sig = tx.signatures.first.signature.signature;
      expect(signer.keyPair.verify(hash, sig), isTrue);
    });

    test('signs over cfg.stellar.network, not a different network', () {
      // Custom network passphrase to prove the configured network is used.
      var customNetwork = flutter_sdk.Network("Custom Wallet SDK Network");
      var stellarConfig = StellarConfiguration(
          customNetwork, "https://horizon-testnet.stellar.org");
      var wallet = Wallet(stellarConfig);

      var signer = SigningKeyPair.random();
      var account = flutter_sdk.Account(signer.address, BigInt.from(7));
      var tx = TxBuilder(account)
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();

      wallet.stellar().sign(tx, signer);

      var sig = tx.signatures.first.signature.signature;
      // Valid against the configured custom network hash.
      expect(signer.keyPair.verify(tx.hash(customNetwork), sig), isTrue);
      // And NOT against the testnet hash, confirming the network was honored.
      expect(
          signer.keyPair.verify(tx.hash(flutter_sdk.Network.TESTNET), sig),
          isFalse);
    });

    test('adds a second signature when signing twice', () {
      var first = SigningKeyPair.random();
      var second = SigningKeyPair.random();
      var account = flutter_sdk.Account(first.address, BigInt.from(3));
      var tx = TxBuilder(account)
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();

      var stellar = Wallet.testNet.stellar();
      stellar.sign(tx, first);
      stellar.sign(tx, second);

      expect(tx.signatures.length, 2);
      var hash = tx.hash(flutter_sdk.Network.TESTNET);
      expect(first.keyPair.verify(hash, tx.signatures[0].signature.signature),
          isTrue);
      expect(second.keyPair.verify(hash, tx.signatures[1].signature.signature),
          isTrue);
    });
  });

  group('Stellar makeFeeBump', () {
    flutter_sdk.Transaction innerTx() {
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(20));
      return TxBuilder(account)
          .transfer(destinationAccountId, NativeAssetId(), "5")
          .build();
    }

    test('sets the fee account to feeAddress.address', () {
      var feeAddress = PublicKeyPair.fromAccountId(feeAccountId);
      var feeBump = Wallet.testNet.stellar().makeFeeBump(feeAddress, innerTx());

      expect(feeBump.feeAccount.ed25519AccountId, feeAccountId);
    });

    test('default base fee falls back to cfg.stellar.baseFee', () {
      // testNet config uses MIN_BASE_FEE (100). Inner tx has 1 op, so the
      // fee bump fee = baseFee * (numOps + 1) = 100 * 2 = 200.
      var feeAddress = PublicKeyPair.fromAccountId(feeAccountId);
      var feeBump = Wallet.testNet.stellar().makeFeeBump(feeAddress, innerTx());

      expect(feeBump.fee, 200);
    });

    test('honors an explicit base fee', () {
      var feeAddress = PublicKeyPair.fromAccountId(feeAccountId);
      var feeBump = Wallet.testNet
          .stellar()
          .makeFeeBump(feeAddress, innerTx(), baseFee: 250);

      // 250 * (1 op + 1) = 500.
      expect(feeBump.fee, 500);
    });

    test('uses the configured default base fee when raised in config', () {
      var stellarConfig = StellarConfiguration(
          flutter_sdk.Network.TESTNET, "https://horizon-testnet.stellar.org",
          baseFee: 300);
      var feeAddress = PublicKeyPair.fromAccountId(feeAccountId);

      var feeBump =
          Wallet(stellarConfig).stellar().makeFeeBump(feeAddress, innerTx());
      // 300 * 2 = 600.
      expect(feeBump.fee, 600);
    });

    test('refuses an inner transaction with a value over its XDR limit', () {
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(20));
      var inner = flutter_sdk.TransactionBuilder(account)
          .addOperation(
            flutter_sdk.ManageDataOperationBuilder(
              "key",
              Uint8List(65),
            ).build(),
          )
          .build();
      var feeAddress = PublicKeyPair.fromAccountId(feeAccountId);

      expect(
        () => Wallet.testNet.stellar().makeFeeBump(feeAddress, inner),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.message,
            'message',
            'The transaction cannot be encoded: '
                'RangeError: XDR length 65 exceeds the declared maximum of 64',
          ),
        ),
      );
    });

    test('refuses an inner transaction with an invalid amount', () {
      var account = flutter_sdk.Account(sourceAccountId, BigInt.from(20));
      var inner = flutter_sdk.TransactionBuilder(account)
          .addOperation(
            flutter_sdk.PaymentOperationBuilder(
              destinationAccountId,
              flutter_sdk.Asset.NATIVE,
              ".5",
            ).build(),
          )
          .build();
      var feeAddress = PublicKeyPair.fromAccountId(feeAccountId);

      expect(
        () => Wallet.testNet.stellar().makeFeeBump(feeAddress, inner),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.message,
            'message',
            'The transaction cannot be encoded: '
                'Exception: Not a decimal amount: .5',
          ),
        ),
      );
    });
  });

  group('Stellar transaction builder factory', () {
    test('fetches the source account from Horizon and increments sequence',
        () async {
      String? requestedPath;
      var mock = MockClient((request) async {
        if (request.method == "GET" &&
            request.url.path.contains("/accounts/")) {
          requestedPath = request.url.path;
          return http.Response(accountJson(sourceAccountId, "42"), 200);
        }
        return http.Response("not found", 404);
      });

      var source = PublicKeyPair.fromAccountId(sourceAccountId);
      var builder = await walletWith(mock).stellar().transaction(source);
      var tx = builder
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();

      // The mocked account was loaded from the correct Horizon endpoint.
      expect(requestedPath, contains("/accounts/$sourceAccountId"));
      // Sequence comes from the mocked account (42) and is incremented to 43.
      expect(tx.sequenceNumber, BigInt.from(43));
      expect(tx.sourceAccount.ed25519AccountId, sourceAccountId);
    });

    test('applies the default base fee from config', () async {
      var mock = MockClient((request) async =>
          http.Response(accountJson(sourceAccountId, "100"), 200));

      var source = PublicKeyPair.fromAccountId(sourceAccountId);
      var builder = await walletWith(mock).stellar().transaction(source);
      var tx = builder
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();

      // testNet default base fee is MIN_BASE_FEE (100), 1 op => fee 100.
      expect(tx.fee, 100);
    });

    test('honors an explicit base fee and memo', () async {
      var mock = MockClient((request) async =>
          http.Response(accountJson(sourceAccountId, "9"), 200));

      var source = PublicKeyPair.fromAccountId(sourceAccountId);
      var builder = await walletWith(mock).stellar().transaction(source,
          baseFee: 200, memo: flutter_sdk.Memo.text("hello"));
      var tx = builder
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();

      expect(tx.fee, 200);
      expect(tx.memo, isA<flutter_sdk.MemoText>());
      expect((tx.memo as flutter_sdk.MemoText).text, "hello");
    });

    test('sets time bounds derived from the timeout', () async {
      var mock = MockClient((request) async =>
          http.Response(accountJson(sourceAccountId, "9"), 200));

      var source = PublicKeyPair.fromAccountId(sourceAccountId);
      var builder = await walletWith(mock)
          .stellar()
          .transaction(source, timeout: const Duration(minutes: 5));
      var tx = builder
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();

      expect(tx.preconditions, isNotNull);
      expect(tx.preconditions!.timeBounds, isNotNull);
      expect(tx.preconditions!.timeBounds!.minTime, 0);
      // maxTime is now + timeout; it must be in the future relative to now.
      var nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      expect(tx.preconditions!.timeBounds!.maxTime, greaterThan(nowSeconds));
    });

    test('throws ValidationException when the account does not exist', () async {
      var mock = MockClient((request) async {
        var body = json.encode({
          'type': 'https://stellar.org/horizon-errors/not_found',
          'title': 'Resource Missing',
          'status': 404,
          'detail': 'The resource at the url requested was not found.'
        });
        return http.Response(body, 404);
      });

      var source = PublicKeyPair.fromAccountId(sourceAccountId);
      expect(
          () => walletWith(mock).stellar().transaction(source),
          throwsA(isA<ValidationException>()));
    });
  });

  group('Stellar submitTransaction', () {
    flutter_sdk.AbstractTransaction signedTx() {
      var signer = SigningKeyPair.random();
      var account = flutter_sdk.Account(signer.address, BigInt.from(1));
      var tx = TxBuilder(account)
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();
      tx.sign(signer.keyPair, flutter_sdk.Network.TESTNET);
      return tx;
    }

    // The response a submit POST gets for a successful transaction. Success
    // is derived from result_xdr (which decodes to txSUCCESS); the
    // 'successful' flag is omitted so the response is not forced through
    // full TransactionResponse parsing.
    String submitSuccessBody() => json.encode({
          'hash':
              'b9d0b2292c4e09e8eb22d036171491e87b8d2086bf8b265874c8d182cb9c9020',
          'ledger': 826150,
          'envelope_xdr': 'AAAAAgAAAAA=',
          'result_xdr': successResultXdr,
          'result_meta_xdr': 'AAAAAwAAAAA=',
          'fee_meta_xdr': 'AAAAAgAAAAA=',
        });

    // The SEP-29 memo-required check looks up the payment destination before
    // the transaction is posted; an ordinary destination has no
    // config.memo_required data entry.
    test('returns true on a successful submission', () async {
      String? capturedTx;
      final requests = <String>[];
      var mock = MockClient((request) async {
        requests.add("${request.method} ${request.url.path}");
        if (request.method == "GET") {
          expect(request.url.path, "/accounts/$destinationAccountId");
          return http.Response(accountJson(destinationAccountId, "7"), 200);
        }
        expect(request.method, "POST");
        expect(request.url.path, contains("/transactions"));
        capturedTx = request.bodyFields['tx'];
        return http.Response(submitSuccessBody(), 200);
      });

      var tx = signedTx();
      var result = await walletWith(mock).stellar().submitTransaction(tx);

      expect(result, isTrue);
      expect(requests,
          ["GET /accounts/$destinationAccountId", "POST /transactions"]);
      // The submitted envelope matches the signed transaction.
      expect(capturedTx, tx.toEnvelopeXdrBase64());
    });

    test('throws TransactionSubmitFailedException on a failed submission',
        () async {
      final requests = <String>[];
      var mock = MockClient((request) async {
        requests.add("${request.method} ${request.url.path}");
        if (request.method == "GET") {
          expect(request.url.path, "/accounts/$destinationAccountId");
          return http.Response(accountJson(destinationAccountId, "7"), 200);
        }
        expect(request.method, "POST");
        var body = json.encode({
          'type': 'https://stellar.org/horizon-errors/transaction_failed',
          'title': 'Transaction Failed',
          'status': 400,
          'extras': {
            'envelope_xdr': 'AAAAAgAAAABFAILED',
            'result_xdr': failedResultXdr,
            'result_codes': {
              'transaction': 'tx_failed',
              'operations': ['op_no_destination']
            }
          }
        });
        return http.Response(body, 400);
      });

      var tx = signedTx();
      try {
        await walletWith(mock).stellar().submitTransaction(tx);
        fail("expected TransactionSubmitFailedException");
      } on TransactionSubmitFailedException catch (e) {
        expect(e.transactionResultCode, "tx_failed");
        expect(e.operationsResultCodes, contains("op_no_destination"));
        expect(e.response.success, isFalse);
      }
      expect(requests,
          ["GET /accounts/$destinationAccountId", "POST /transactions"]);
    });

    // Horizon answers an envelope it cannot decode with a problem whose
    // extras echo the envelope and carry no result XDR.
    test('throws TransactionSubmitFailedException for a rejection without a '
        'result XDR', () async {
      var mock = MockClient((request) async {
        if (request.method == "GET") {
          return http.Response(accountJson(destinationAccountId, "7"), 200);
        }
        var body = json.encode({
          'type': 'https://stellar.org/horizon-errors/transaction_malformed',
          'title': 'Transaction Malformed',
          'status': 400,
          'detail':
              'Horizon could not decode the transaction envelope in '
              'this request.',
          'extras': {'envelope_xdr': request.bodyFields['tx'], 'error': {}},
        });
        return http.Response(body, 400);
      });

      var tx = signedTx();
      try {
        await walletWith(mock).stellar().submitTransaction(tx);
        fail("expected TransactionSubmitFailedException");
      } on TransactionSubmitFailedException catch (e) {
        expect(e.message, "Submit transaction failed with code <unknown>.");
        expect(e.transactionResultCode, isNull);
        expect(e.operationsResultCodes, isNull);
        expect(e.response.success, isFalse);
        expect(e.response.extras!.envelopeXdr, tx.toEnvelopeXdrBase64());
        expect(e.response.extras!.resultXdr, isNull);
      }
    });

    // Answers account lookups: [memoRequiredAccountId] carries
    // config.memo_required = 1 ("MQ==" is base64 of "1"), every other account
    // is an ordinary one. Records each request; a POST is answered as a
    // successful submission.
    MockClient memoRequiredMock(
        String memoRequiredAccountId, List<String> requests) {
      return MockClient((request) async {
        requests.add("${request.method} ${request.url.path}");
        if (request.method == "GET" &&
            request.url.path.startsWith("/accounts/")) {
          final accountId = request.url.pathSegments.last;
          final data = accountId == memoRequiredAccountId
              ? {'config.memo_required': 'MQ=='}
              : <String, String>{};
          return http.Response(accountJson(accountId, "7", data: data), 200);
        }
        return http.Response(submitSuccessBody(), 200);
      });
    }

    test(
        'throws AccountRequiresMemoException and posts nothing when the '
        'destination requires a memo', () async {
      final requests = <String>[];
      var mock = memoRequiredMock(destinationAccountId, requests);

      var tx = signedTx();
      try {
        await walletWith(mock).stellar().submitTransaction(tx);
        fail("expected AccountRequiresMemoException");
      } on flutter_sdk.AccountRequiresMemoException catch (e) {
        expect(e.accountId, destinationAccountId);
        expect(e.operationIndex, 0);
      }
      expect(requests, ["GET /accounts/$destinationAccountId"]);
    });

    test(
        'throws AccountRequiresMemoException for a fee bump whose inner '
        'transaction pays a memo-required destination', () async {
      final requests = <String>[];
      var mock = memoRequiredMock(destinationAccountId, requests);
      var wallet = walletWith(mock);
      var stellar = wallet.stellar();

      // The first payment goes to an ordinary account, the second to the
      // memo-required one, so the reported operation index is 1.
      var signer = SigningKeyPair.random();
      var account = flutter_sdk.Account(signer.address, BigInt.from(1));
      var inner = TxBuilder(account)
          .transfer(issuerAccountId, NativeAssetId(), "1")
          .transfer(destinationAccountId, NativeAssetId(), "1")
          .build();
      stellar.sign(inner, signer);
      var feeSigner = SigningKeyPair.random();
      var feeBump = stellar.makeFeeBump(feeSigner, inner);
      stellar.sign(feeBump, feeSigner);

      try {
        await stellar.submitTransaction(feeBump);
        fail("expected AccountRequiresMemoException");
      } on flutter_sdk.AccountRequiresMemoException catch (e) {
        expect(e.accountId, destinationAccountId);
        expect(e.operationIndex, 1);
      }
      expect(requests, [
        "GET /accounts/$issuerAccountId",
        "GET /accounts/$destinationAccountId"
      ]);
    });
  });

  group('Stellar findStrictSendPathForDestinationAddress', () {
    test('maps a path response and captures request parameters', () async {
      Map<String, String> capturedParams = {};
      var mock = MockClient((request) async {
        expect(request.url.path, contains("/paths/strict-send"));
        capturedParams = request.url.queryParameters;
        var record = {
          'source_asset_type': 'native',
          'source_amount': '10.0000000',
          'destination_asset_type': 'credit_alphanum4',
          'destination_asset_code': 'USD',
          'destination_asset_issuer': issuerAccountId,
          'destination_amount': '38.0671000',
          'path': [
            {
              'asset_type': 'credit_alphanum4',
              'asset_code': 'EUR',
              'asset_issuer': intermediateIssuerId
            }
          ]
        };
        return http.Response(pathsPageJson(record), 200);
      });

      var paths = await walletWith(mock)
          .stellar()
          .findStrictSendPathForDestinationAddress(
              NativeAssetId(), "10", destinationAccountId);

      // outbound request parameters were forwarded.
      expect(capturedParams['source_asset_type'], 'native');
      expect(capturedParams['source_amount'], '10');
      expect(capturedParams['destination_account'], destinationAccountId);

      expect(paths.length, 1);
      var path = paths.first;
      expect(path.sourceAsset, isA<NativeAssetId>());
      expect(path.sourceAmount, '10.0000000');
      var dest = path.destinationAsset as IssuedAssetId;
      expect(dest.code, 'USD');
      expect(dest.issuer, issuerAccountId);
      expect(path.destinationAmount, '38.0671000');
      expect(path.path.length, 1);
      var hop = path.path.first as IssuedAssetId;
      expect(hop.code, 'EUR');
      expect(hop.issuer, intermediateIssuerId);
    });

    test('preserves the order and amounts of multiple paths', () async {
      var mock = MockClient((request) async {
        var page = {
          '_embedded': {
            'records': [
              {
                'source_asset_type': 'native',
                'source_amount': '922337203685.4775807',
                'destination_asset_type': 'credit_alphanum4',
                'destination_asset_code': 'USD',
                'destination_asset_issuer': issuerAccountId,
                'destination_amount': '1.0000000',
                'path': []
              },
              {
                'source_asset_type': 'native',
                'source_amount': '0.0000001',
                'destination_asset_type': 'credit_alphanum4',
                'destination_asset_code': 'USD',
                'destination_asset_issuer': issuerAccountId,
                'destination_amount': '2.0000000',
                'path': []
              }
            ]
          }
        };
        return http.Response(json.encode(page), 200);
      });

      var paths = await walletWith(mock)
          .stellar()
          .findStrictSendPathForDestinationAddress(
              NativeAssetId(), "1", destinationAccountId);

      expect(paths.length, 2);
      // Large amount preserved exactly (int64 max in stroops).
      expect(paths[0].sourceAmount, '922337203685.4775807');
      // Smallest representable amount preserved exactly.
      expect(paths[1].sourceAmount, '0.0000001');
    });

    test('rethrows a Horizon error as HorizonRequestFailedException',
        () async {
      // Path-finding surfaces request failures instead of returning [], so a
      // caller can distinguish "no paths" from "request failed".
      expect(
        () => walletWith(failingClient())
            .stellar()
            .findStrictSendPathForDestinationAddress(
                NativeAssetId(), "10", destinationAccountId),
        throwsA(isA<HorizonRequestFailedException>()),
      );
    });
  });

  group('Stellar findStrictSendPathForDestinationAssets', () {
    test('maps a path response and forwards destination assets', () async {
      Map<String, String> capturedParams = {};
      var mock = MockClient((request) async {
        expect(request.url.path, contains("/paths/strict-send"));
        capturedParams = request.url.queryParameters;
        var record = {
          'source_asset_type': 'credit_alphanum4',
          'source_asset_code': 'USD',
          'source_asset_issuer': issuerAccountId,
          'source_amount': '5.0000000',
          'destination_asset_type': 'native',
          'destination_amount': '7.5000000',
          'path': []
        };
        return http.Response(pathsPageJson(record), 200);
      });

      var usd = IssuedAssetId(code: "USD", issuer: issuerAccountId);
      var paths = await walletWith(mock)
          .stellar()
          .findStrictSendPathForDestinationAssets(usd, "5", [NativeAssetId()]);

      expect(capturedParams['source_asset_code'], 'USD');
      expect(capturedParams['source_asset_issuer'], issuerAccountId);
      expect(capturedParams['source_amount'], '5');
      expect(capturedParams['destination_assets'], 'native');

      expect(paths.length, 1);
      var path = paths.first;
      var src = path.sourceAsset as IssuedAssetId;
      expect(src.code, 'USD');
      expect(path.destinationAsset, isA<NativeAssetId>());
      expect(path.destinationAmount, '7.5000000');
      expect(path.path, isEmpty);
    });

    test('rethrows a Horizon error as HorizonRequestFailedException',
        () async {
      var usd = IssuedAssetId(code: "USD", issuer: issuerAccountId);
      expect(
        () => walletWith(failingClient())
            .stellar()
            .findStrictSendPathForDestinationAssets(usd, "5", [NativeAssetId()]),
        throwsA(isA<HorizonRequestFailedException>()),
      );
    });
  });

  group('Stellar findStrictReceivePathForSourceAssets', () {
    test('maps a path response and forwards source assets', () async {
      Map<String, String> capturedParams = {};
      var mock = MockClient((request) async {
        expect(request.url.path, contains("/paths/strict-receive"));
        capturedParams = request.url.queryParameters;
        var record = {
          'source_asset_type': 'native',
          'source_amount': '12.0000000',
          'destination_asset_type': 'credit_alphanum4',
          'destination_asset_code': 'USD',
          'destination_asset_issuer': issuerAccountId,
          'destination_amount': '4.0000000',
          'path': []
        };
        return http.Response(pathsPageJson(record), 200);
      });

      var usd = IssuedAssetId(code: "USD", issuer: issuerAccountId);
      var paths = await walletWith(mock)
          .stellar()
          .findStrictReceivePathForSourceAssets(usd, "4", [NativeAssetId()]);

      expect(capturedParams['destination_asset_code'], 'USD');
      expect(capturedParams['destination_asset_issuer'], issuerAccountId);
      expect(capturedParams['destination_amount'], '4');
      expect(capturedParams['source_assets'], 'native');

      expect(paths.length, 1);
      var path = paths.first;
      expect(path.sourceAsset, isA<NativeAssetId>());
      expect(path.sourceAmount, '12.0000000');
      var dest = path.destinationAsset as IssuedAssetId;
      expect(dest.code, 'USD');
      expect(path.destinationAmount, '4.0000000');
    });

    test('rethrows a Horizon error as HorizonRequestFailedException',
        () async {
      var usd = IssuedAssetId(code: "USD", issuer: issuerAccountId);
      expect(
        () => walletWith(failingClient())
            .stellar()
            .findStrictReceivePathForSourceAssets(usd, "4", [NativeAssetId()]),
        throwsA(isA<HorizonRequestFailedException>()),
      );
    });
  });

  group('Stellar findStrictReceivePathForSourceAddress', () {
    test('maps a path response and forwards the source account', () async {
      Map<String, String> capturedParams = {};
      var mock = MockClient((request) async {
        expect(request.url.path, contains("/paths/strict-receive"));
        capturedParams = request.url.queryParameters;
        var record = {
          'source_asset_type': 'credit_alphanum4',
          'source_asset_code': 'EUR',
          'source_asset_issuer': intermediateIssuerId,
          'source_amount': '3.0000000',
          'destination_asset_type': 'credit_alphanum4',
          'destination_asset_code': 'USD',
          'destination_asset_issuer': issuerAccountId,
          'destination_amount': '2.5000000',
          'path': [
            {'asset_type': 'native'}
          ]
        };
        return http.Response(pathsPageJson(record), 200);
      });

      var usd = IssuedAssetId(code: "USD", issuer: issuerAccountId);
      var paths = await walletWith(mock)
          .stellar()
          .findStrictReceivePathForSourceAddress(usd, "2.5", sourceAccountId);

      expect(capturedParams['destination_asset_code'], 'USD');
      expect(capturedParams['destination_amount'], '2.5');
      expect(capturedParams['source_account'], sourceAccountId);

      expect(paths.length, 1);
      var path = paths.first;
      var src = path.sourceAsset as IssuedAssetId;
      expect(src.code, 'EUR');
      expect(path.sourceAmount, '3.0000000');
      expect(path.destinationAmount, '2.5000000');
      // intermediate native hop preserved.
      expect(path.path.length, 1);
      expect(path.path.first, isA<NativeAssetId>());
    });

    test('rethrows a Horizon error as HorizonRequestFailedException',
        () async {
      var usd = IssuedAssetId(code: "USD", issuer: issuerAccountId);
      expect(
        () => walletWith(failingClient())
            .stellar()
            .findStrictReceivePathForSourceAddress(usd, "2.5", sourceAccountId),
        throwsA(isA<HorizonRequestFailedException>()),
      );
    });
  });
}
