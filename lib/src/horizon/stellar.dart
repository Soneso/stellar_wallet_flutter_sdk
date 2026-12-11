// Copyright 2023 The Stellar Wallet Flutter SDK Authors. All rights reserved.
// Use of this source code is governed by a license that can be
// found in the LICENSE file.

import 'dart:math';

import 'package:logger/logger.dart';

import 'package:stellar_flutter_sdk/stellar_flutter_sdk.dart' as flutter_sdk;
import 'package:stellar_wallet_flutter_sdk/src/horizon/transaction_encoding.dart';
import 'package:stellar_wallet_flutter_sdk/stellar_wallet_flutter_sdk.dart';

/// Interaction with the Stellar Network.
/// Do not create this object directly, use the Wallet class.
class Stellar {
  /// Configurations.
  Config cfg;

  /// Constructor.
  Stellar(this.cfg);

  /// Returns an [AccountService] instance for managing Stellar accounts.
  AccountService account() {
    return AccountService(cfg);
  }

  /// Submit a [signedTransaction] to the Stellar Network. Returns true if submitted successfully.
  /// Throws [TransactionSubmitFailedException] when submission failed.
  ///
  /// Before submitting, `stellar_flutter_sdk` runs the SEP-29 memo-required
  /// check. For a transaction without a memo, it makes up to one Horizon
  /// lookup per distinct non-muxed payment, path payment or account merge
  /// destination, in operation order (for a fee bump transaction, of the
  /// inner transaction), stopping on the first memo requirement or lookup
  /// failure. Throws [flutter_sdk.AccountRequiresMemoException] when a
  /// destination has the `config.memo_required` data entry set to `1`. A 404
  /// is skipped. Other lookup failures propagate: [flutter_sdk.ErrorResponse]
  /// for an HTTP error, [flutter_sdk.TooManyRequestsException] for a rate
  /// limit, `http.ClientException` for a transport failure, or a decoding
  /// error such as [FormatException] or [TypeError] for a malformed account
  /// response. [TypeError] is not caught by `on Exception catch`. In all these
  /// cases nothing is submitted.
  Future<bool> submitTransaction(
      flutter_sdk.AbstractTransaction signedTransaction) async {
    var sdk = server;
    try {
      var txEnv = signedTransaction.toEnvelopeXdrBase64();
      flutter_sdk.SubmitTransactionResponse response =
          await sdk.submitTransactionEnvelopeXdrBase64(txEnv);
      if (!response.success) {
        throw TransactionSubmitFailedException(response);
      }
      return true;
    } catch (e) {
      if (e is flutter_sdk.SubmitTransactionTimeoutResponseException) {
        // timed out. Resubmitting...
        return await submitTransaction(signedTransaction);
      } else {
        rethrow;
      }
    }
  }

  /// Builds a transaction for [sourceAddress] with [buildingFunction], signs
  /// it with [sourceAddress] and submits it to the Stellar Network. See
  /// [submitWithFeeIncreaseAndSignerFunction] for the retry behavior and the
  /// thrown exceptions.
  Future<bool> submitWithFeeIncrease(
      {required SigningKeyPair sourceAddress,
      required Duration timeout,
      required int baseFeeIncrease,
      required int maxBaseFee,
      required Function(TxBuilder builder) buildingFunction,
      int? baseFee,
      flutter_sdk.Memo? memo}) async {
    return await submitWithFeeIncreaseAndSignerFunction(
        sourceAddress: sourceAddress,
        timeout: timeout,
        baseFeeIncrease: baseFeeIncrease,
        maxBaseFee: maxBaseFee,
        buildingFunction: (builder) => buildingFunction(builder),
        signerFunction: (transaction) => sign(transaction, sourceAddress),
        baseFee: baseFee,
        memo: memo);
  }

  /// Builds a transaction for [sourceAddress] with [buildingFunction], signs
  /// it with [signerFunction] and submits it to the Stellar Network. When the
  /// submission times out, the transaction is rebuilt with a base fee of its
  /// previous total fee plus [baseFeeIncrease], capped at [maxBaseFee], and
  /// submitted again.
  /// Returns true if submitted successfully.
  /// Throws [TransactionSubmitFailedException] when submission failed.
  ///
  /// Before submitting, `stellar_flutter_sdk` runs the SEP-29 memo-required
  /// check. For a transaction without a memo, it makes up to one Horizon
  /// lookup per distinct non-muxed payment, path payment or account merge
  /// destination, in operation order, stopping on the first memo
  /// requirement or lookup failure. Throws
  /// [flutter_sdk.AccountRequiresMemoException] when a destination has the
  /// `config.memo_required` data entry set to `1`. A 404 is skipped. Other
  /// lookup failures propagate: [flutter_sdk.ErrorResponse] for an HTTP error,
  /// [flutter_sdk.TooManyRequestsException] for a rate limit,
  /// `http.ClientException` for a transport failure, or a decoding error such
  /// as [FormatException] or [TypeError] for a malformed account response.
  /// [TypeError] is not caught by `on Exception catch`. In all these cases
  /// nothing is submitted.
  Future<bool> submitWithFeeIncreaseAndSignerFunction(
      {required AccountKeyPair sourceAddress,
      required Duration timeout,
      required int baseFeeIncrease,
      required int maxBaseFee,
      required Function(TxBuilder builder) buildingFunction,
      required Function(flutter_sdk.AbstractTransaction transaction)
          signerFunction,
      int? baseFee,
      flutter_sdk.Memo? memo}) async {
    var sdk = server;

    var txBuilder = await transaction(sourceAddress,
        timeout: timeout, baseFee: baseFee, memo: memo);
    buildingFunction(txBuilder);

    var tx = txBuilder.build();
    signerFunction(tx);

    try {
      var txEnv = tx.toEnvelopeXdrBase64();
      flutter_sdk.SubmitTransactionResponse response =
          await sdk.submitTransactionEnvelopeXdrBase64(txEnv);
      if (!response.success) {
        throw TransactionSubmitFailedException(response);
      }
      return true;
    } catch (e) {
      if (e is flutter_sdk.SubmitTransactionTimeoutResponseException) {
        // Transaction has expired, Increasing fee.
        var newFee = min(maxBaseFee, tx.fee + baseFeeIncrease);
        Logger().d("Transaction has expired. Increasing fee to $newFee Stroops.");
        return await submitWithFeeIncreaseAndSignerFunction(
            sourceAddress: sourceAddress,
            timeout: timeout,
            baseFeeIncrease: baseFeeIncrease,
            maxBaseFee: maxBaseFee,
            buildingFunction: buildingFunction,
            signerFunction: signerFunction,
            baseFee: newFee,
            memo: memo);
      } else {
        rethrow;
      }
    }
  }

  /// Decode transaction from the given [xdr] base 64 string.
  ///
  /// Throws [FormatException] when [xdr] is not base64.
  /// For a malformed envelope, `stellar_flutter_sdk` throws [RangeError] for
  /// a negative array count or length, a count or length exceeding the
  /// remaining input, a read past the input, or a value over its XDR
  /// maximum, such as more than 100 operations or a data value over 64
  /// bytes. A zero price denominator throws [ArgumentError]; other invalid
  /// content, such as an unknown union discriminant, throws an [Exception].
  /// [RangeError] and [ArgumentError] are not caught by `on Exception catch`.
  /// An envelope that nests a recursive XDR type, such as a claim predicate
  /// or a contract value, deeper than 500 levels throws an [Exception] whose
  /// message names the limit. Envelopes that the network accepts stay within
  /// this limit.
  flutter_sdk.AbstractTransaction decodeTransaction(String xdr) {
    return flutter_sdk.AbstractTransaction.fromEnvelopeXdrString(xdr);
  }

  /// Creates builder that allows to form Stellar transaction, adding Stellar's
  /// operations https://developers.stellar.org/docs/fundamentals-and-concepts/list-of-operations#payment
  /// Parameters are the [sourceAddress] of the account initiating a transaction.
  /// [baseFee] that will be used for this transaction. If not specified
  /// [cfg.stellar.baseFee] will be used.
  /// Optional [timeout] Duration after which transaction expires. If not specified,
  /// [cfg.stellar.defaultTimeout] will be used.
  /// optional transaction [memo]. Returns [TxBuilder], the transaction builder.
  Future<TxBuilder> transaction(AccountKeyPair sourceAddress,
      {Duration? timeout, int? baseFee, flutter_sdk.Memo? memo}) async {
    var accountService = account();
    var accountResponse = await accountService.getInfo(sourceAddress.address);
    var txBaseFee = baseFee ?? cfg.stellar.baseFee;
    var txBuilder = TxBuilder(accountResponse).setBaseFee(txBaseFee);
    if (memo != null) {
      txBuilder = txBuilder.setMemo(memo);
    }

    var txTimeout = timeout ?? cfg.stellar.defaultTimeout;
    var timeBounds = flutter_sdk.TimeBounds(
        0, DateTime.now().add(txTimeout).millisecondsSinceEpoch ~/ 1000);
    txBuilder = txBuilder.setTimeBounds(timeBounds);

    return txBuilder;
  }

  Future<bool> fundTestNetAccount(String address) async {
    return await flutter_sdk.FriendBot.fundTestAccount(address);
  }

  /// Server (flutter sdk) allowing you to query data from Horizon.
  flutter_sdk.StellarSDK get server {
    var sdk = flutter_sdk.StellarSDK(cfg.stellar.horizonUrl);
    final defaultClient = cfg.app.defaultClient;
    if (defaultClient != null) {
      sdk.httpClient = defaultClient;
    }
    return sdk;
  }

  /// Signs the transaction with the given keypair. Uses the network from [cfg.stellar.network].
  void sign(flutter_sdk.AbstractTransaction tx, SigningKeyPair keyPair) {
    tx.sign(keyPair.keyPair, cfg.stellar.network);
  }

  /// Creates and returns a [FeeBumpTransaction] (see https://developers.stellar.org/docs/encyclopedia/fee-bump-transactions).
  /// for the given [feeAddress] that will pay the transaction's fee and
  /// the [transaction] for which fee should be paid (inner transaction).
  /// Optional parameter is [baseFee] If not specified, [cfg.stellar.baseFee] will be used.
  ///
  /// Throws a [ValidationException] whose message holds the reason of
  /// `stellar_flutter_sdk` when the SDK refuses to encode the inner
  /// transaction or the fee bump transaction, such as for an inner transaction
  /// that holds an invalid amount or a value over its XDR limit.
  flutter_sdk.FeeBumpTransaction makeFeeBump(
      AccountKeyPair feeAddress, flutter_sdk.Transaction transaction,
      {int? baseFee}) {
    var txBaseFee = baseFee ?? cfg.stellar.baseFee;
    // An inner transaction built without the wallet's builders has not been
    // checked. The SDK converts it when it creates the builder, which refuses
    // an invalid amount, and checks the XDR limits only when it encodes.
    final txBuilder = refusalAsValidation(
      'The transaction cannot be encoded',
      () => flutter_sdk.FeeBumpTransactionBuilder(transaction),
    );
    var feeBump = txBuilder
        .setBaseFee(txBaseFee)
        .setFeeAccount(feeAddress.address)
        .build();
    checkEncodable(feeBump);
    return feeBump;
  }

  /// Fetches available paths on the Stellar network between the [destinationAddress], and the [sourceAssetId] sent by the source account
  /// considering the given [sourceAmount]. Returns an array of payment paths that can be selected for the transaction.
  /// Returns an empty list if no payment path could be found.
  Future<List<PaymentPath>> findStrictSendPathForDestinationAddress(StellarAssetId sourceAssetId,
      String sourceAmount, String destinationAddress) async {
    final sdk = server;
    List<PaymentPath> result = List<PaymentPath>.empty(growable: true);

    try {
      flutter_sdk.Page<flutter_sdk.PathResponse> strictSendPaths = await sdk
          .strictSendPaths
          .sourceAsset(sourceAssetId.toAsset())
          .sourceAmount(sourceAmount)
          .destinationAccount(destinationAddress)
          .execute();

      for (final record in strictSendPaths.records) {
        result.add(PaymentPath.fromPathResponse(record));
      }
    } catch (e) {
      if (e is flutter_sdk.ErrorResponse) {
        throw HorizonRequestFailedException(e);
      }
      rethrow;
    }

    return result;
  }

  /// Fetches available paths on the Stellar network between the [sourceAssetId] sent by the source account
  /// and the given [destinationAssets] considering the [sourceAmount].
  /// Returns an array of payment paths that can be selected for the transaction.
  /// Returns an empty list if no payment path could be found.
  Future<List<PaymentPath>> findStrictSendPathForDestinationAssets(StellarAssetId sourceAssetId,
      String sourceAmount, List<StellarAssetId> destinationAssets) async {
    final sdk = server;
    List<PaymentPath> result = List<PaymentPath>.empty(growable: true);

    try {
      List<flutter_sdk.Asset> sdkDestinationAssets =
      List<flutter_sdk.Asset>.empty(growable: true);
      for (final asset in destinationAssets) {
        sdkDestinationAssets.add(asset.toAsset());
      }

      flutter_sdk.Page<flutter_sdk.PathResponse> strictSendPaths = await sdk
          .strictSendPaths
          .sourceAsset(sourceAssetId.toAsset())
          .sourceAmount(sourceAmount)
          .destinationAssets(sdkDestinationAssets)
          .execute();

      for (final record in strictSendPaths.records) {
        result.add(PaymentPath.fromPathResponse(record));
      }
    } catch (e) {
      if (e is flutter_sdk.ErrorResponse) {
        throw HorizonRequestFailedException(e);
      }
      rethrow;
    }

    return result;
  }

  /// Fetches available payment paths on the Stellar network between the given [sourceAssets],
  /// the [destinationAssetId] considering the given [destinationAmount] to be received by the destination.
  /// Returns an array of payment paths that can be selected for the transaction.
  /// Returns an empty list if no payment path could be found.
  Future<List<PaymentPath>> findStrictReceivePathForSourceAssets(
      StellarAssetId destinationAssetId,
      String destinationAmount,
      List<StellarAssetId> sourceAssets) async {
    final sdk = server;
    List<PaymentPath> result = List<PaymentPath>.empty(growable: true);

    try {
      List<flutter_sdk.Asset> sdkSourceAssets =
          List<flutter_sdk.Asset>.empty(growable: true);
      for (final asset in sourceAssets) {
        sdkSourceAssets.add(asset.toAsset());
      }

      flutter_sdk.Page<flutter_sdk.PathResponse> strictSendPaths = await sdk
          .strictReceivePaths
          .destinationAsset(destinationAssetId.toAsset())
          .destinationAmount(destinationAmount)
          .sourceAssets(sdkSourceAssets)
          .execute();

      for (final record in strictSendPaths.records) {
        result.add(PaymentPath.fromPathResponse(record));
      }
    } catch (e) {
      if (e is flutter_sdk.ErrorResponse) {
        throw HorizonRequestFailedException(e);
      }
      rethrow;
    }

    return result;
  }

  /// Fetches available payment paths on the Stellar network between the assets hold by the [sourceAddress],
  /// the [destinationAssetId] considering the given [destinationAmount] to be received by the destination.
  /// Returns an array of payment paths that can be selected for the transaction.
  /// Returns an empty list if no payment path could be found.
  Future<List<PaymentPath>> findStrictReceivePathForSourceAddress(
      StellarAssetId destinationAssetId,
      String destinationAmount,
      String sourceAddress) async {
    final sdk = server;
    List<PaymentPath> result = List<PaymentPath>.empty(growable: true);

    try {
      flutter_sdk.Page<flutter_sdk.PathResponse> strictSendPaths = await sdk
          .strictReceivePaths
          .destinationAsset(destinationAssetId.toAsset())
          .destinationAmount(destinationAmount)
          .sourceAccount(sourceAddress)
          .execute();

      for (final record in strictSendPaths.records) {
        result.add(PaymentPath.fromPathResponse(record));
      }
    } catch (e) {
      if (e is flutter_sdk.ErrorResponse) {
        throw HorizonRequestFailedException(e);
      }
      rethrow;
    }

    return result;
  }
}

/// used as a result when fetching path payments.
class PaymentPath {
  String sourceAmount;
  StellarAssetId sourceAsset;

  String destinationAmount;
  StellarAssetId destinationAsset;

  List<StellarAssetId> path;

  PaymentPath(this.sourceAmount, this.sourceAsset, this.destinationAmount,
      this.destinationAsset, this.path);

  static PaymentPath fromPathResponse(flutter_sdk.PathResponse response) {
    final sourceAsset = StellarAssetId.fromAsset(response.sourceAsset);
    final sourceAmount = response.sourceAmount;
    final destinationAsset =
        StellarAssetId.fromAsset(response.destinationAsset);
    final destinationAmount = response.destinationAmount;
    List<StellarAssetId> path = List<StellarAssetId>.empty(growable: true);
    for (final asset in response.path) {
      path.add(StellarAssetId.fromAsset(asset));
    }
    return PaymentPath(
        sourceAmount, sourceAsset, destinationAmount, destinationAsset, path);
  }
}
