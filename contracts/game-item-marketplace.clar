(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ITEM_NOT_FOUND (err u101))
(define-constant ERR_INSUFFICIENT_BALANCE (err u102))
(define-constant ERR_AUCTION_NOT_FOUND (err u103))
(define-constant ERR_AUCTION_ENDED (err u104))
(define-constant ERR_AUCTION_ACTIVE (err u105))
(define-constant ERR_BID_TOO_LOW (err u106))
(define-constant ERR_INVALID_AMOUNT (err u107))
(define-constant ERR_SELF_BID (err u108))
(define-constant ERR_TRANSFER_FAILED (err u109))
(define-constant ERR_TRADE_NOT_FOUND (err u110))
(define-constant ERR_TRADE_EXPIRED (err u111))
(define-constant ERR_SELF_TRADE (err u112))
(define-constant ERR_INVALID_FEE (err u113))
(define-constant ERR_LISTING_NOT_FOUND (err u114))
(define-constant ERR_LISTING_INACTIVE (err u115))
(define-constant ERR_SELF_PURCHASE (err u116))

(define-constant ERR_OFFER_NOT_FOUND (err u117))
(define-constant ERR_OFFER_INACTIVE (err u118))
(define-constant ERR_OFFER_EXPIRED (err u119))

(define-map game-items 
  { item-id: uint } 
  { 
    name: (string-ascii 50),
    creator: principal,
    total-supply: uint,
    item-type: (string-ascii 20)
  }
)

(define-map item-balances 
  { owner: principal, item-id: uint } 
  { balance: uint }
)

(define-map item-approvals 
  { owner: principal, operator: principal, item-id: uint } 
  { approved: bool }
)

(define-map auctions 
  { auction-id: uint } 
  { 
    item-id: uint,
    seller: principal,
    amount: uint,
    starting-price: uint,
    current-bid: uint,
    highest-bidder: (optional principal),
    end-block: uint,
    active: bool
  }
)

(define-map trades 
  { trade-id: uint } 
  { 
    proposer: principal,
    proposed-item-id: uint,
    proposed-amount: uint,
    requested-item-id: uint,
    requested-amount: uint,
    counterparty: principal,
    expiry-block: uint,
    active: bool
  }
)

(define-map fee-balances 
  { recipient: principal } 
  { balance: uint }
)

(define-map listings 
  { listing-id: uint } 
  { 
    item-id: uint,
    seller: principal,
    amount: uint,
    price: uint,
    active: bool
  }
)

(define-map offers 
  { offer-id: uint } 
  { 
    item-id: uint,
    buyer: principal,
    amount: uint,
    price: uint,
    expiry-block: uint,
    active: bool
  }
)

(define-data-var marketplace-fee-rate uint u250)
(define-data-var creator-royalty-rate uint u500)
(define-data-var next-item-id uint u1)
(define-data-var next-auction-id uint u1)
(define-data-var next-trade-id uint u1)
(define-data-var next-listing-id uint u1)
(define-data-var next-offer-id uint u1)

(define-public (create-item (name (string-ascii 50)) (total-supply uint) (item-type (string-ascii 20)))
  (let ((item-id (var-get next-item-id)))
    (asserts! (> total-supply u0) ERR_INVALID_AMOUNT)
    (map-set game-items 
      { item-id: item-id }
      { 
        name: name,
        creator: tx-sender,
        total-supply: total-supply,
        item-type: item-type
      }
    )
    (map-set item-balances 
      { owner: tx-sender, item-id: item-id }
      { balance: total-supply }
    )
    (var-set next-item-id (+ item-id u1))
    (ok item-id)
  )
)

(define-public (mint-additional (item-id uint) (amount uint) (recipient principal))
  (let ((item (unwrap! (map-get? game-items { item-id: item-id }) ERR_ITEM_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get creator item)) ERR_NOT_AUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (let ((current-balance (default-to u0 (get balance (map-get? item-balances { owner: recipient, item-id: item-id })))))
      (map-set item-balances 
        { owner: recipient, item-id: item-id }
        { balance: (+ current-balance amount) }
      )
      (map-set game-items 
        { item-id: item-id }
        (merge item { total-supply: (+ (get total-supply item) amount) })
      )
      (ok true)
    )
  )
)

(define-public (transfer (from principal) (to principal) (item-id uint) (amount uint))
  (let ((sender-balance (default-to u0 (get balance (map-get? item-balances { owner: from, item-id: item-id }))))
        (recipient-balance (default-to u0 (get balance (map-get? item-balances { owner: to, item-id: item-id })))))
    (asserts! (or (is-eq tx-sender from) (is-approved from tx-sender item-id)) ERR_NOT_AUTHORIZED)
    (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (map-set item-balances 
      { owner: from, item-id: item-id }
      { balance: (- sender-balance amount) }
    )
    (map-set item-balances 
      { owner: to, item-id: item-id }
      { balance: (+ recipient-balance amount) }
    )
    (ok true)
  )
)

(define-public (set-approval (operator principal) (item-id uint) (approved bool))
  (begin
    (map-set item-approvals 
      { owner: tx-sender, operator: operator, item-id: item-id }
      { approved: approved }
    )
    (ok true)
  )
)

(define-public (create-auction (item-id uint) (amount uint) (starting-price uint) (duration uint))
  (let ((auction-id (var-get next-auction-id))
        (sender-balance (default-to u0 (get balance (map-get? item-balances { owner: tx-sender, item-id: item-id })))))
    (asserts! (is-some (map-get? game-items { item-id: item-id })) ERR_ITEM_NOT_FOUND)
    (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> starting-price u0) ERR_INVALID_AMOUNT)
    (asserts! (> duration u0) ERR_INVALID_AMOUNT)
    (map-set item-balances 
      { owner: tx-sender, item-id: item-id }
      { balance: (- sender-balance amount) }
    )
    (map-set auctions 
      { auction-id: auction-id }
      { 
        item-id: item-id,
        seller: tx-sender,
        amount: amount,
        starting-price: starting-price,
        current-bid: u0,
        highest-bidder: none,
        end-block: (+ stacks-block-height duration),
        active: true
      }
    )
    (var-set next-auction-id (+ auction-id u1))
    (ok auction-id)
  )
)

(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let ((auction (unwrap! (map-get? auctions { auction-id: auction-id }) ERR_AUCTION_NOT_FOUND)))
    (asserts! (get active auction) ERR_AUCTION_ENDED)
    (asserts! (< stacks-block-height (get end-block auction)) ERR_AUCTION_ENDED)
    (asserts! (not (is-eq tx-sender (get seller auction))) ERR_SELF_BID)
    (asserts! (> bid-amount (max-helper (get starting-price auction) (get current-bid auction))) ERR_BID_TOO_LOW)
    (asserts! (> bid-amount u0) ERR_INVALID_AMOUNT)
    (match (get highest-bidder auction)
      previous-bidder (unwrap! (stx-transfer? (get current-bid auction) (as-contract tx-sender) previous-bidder) ERR_TRANSFER_FAILED)
      true
    )
    (unwrap! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)) ERR_TRANSFER_FAILED)
    (map-set auctions 
      { auction-id: auction-id }
      (merge auction { 
        current-bid: bid-amount,
        highest-bidder: (some tx-sender)
      })
    )
    (ok true)
  )
)

(define-public (end-auction (auction-id uint))
  (let ((auction (unwrap! (map-get? auctions { auction-id: auction-id }) ERR_AUCTION_NOT_FOUND)))
    (asserts! (get active auction) ERR_AUCTION_ENDED)
    (asserts! (>= stacks-block-height (get end-block auction)) ERR_AUCTION_ACTIVE)
    (match (get highest-bidder auction)
      winner (let ((sale-price (get current-bid auction))
                   (item (unwrap! (map-get? game-items { item-id: (get item-id auction) }) ERR_ITEM_NOT_FOUND))
                   (marketplace-fee (/ (* sale-price (var-get marketplace-fee-rate)) u10000))
                   (creator-royalty (/ (* sale-price (var-get creator-royalty-rate)) u10000))
                   (seller-amount (- (- sale-price marketplace-fee) creator-royalty)))
        (unwrap! (as-contract (stx-transfer? seller-amount tx-sender (get seller auction))) ERR_TRANSFER_FAILED)
        (unwrap! (as-contract (stx-transfer? marketplace-fee tx-sender CONTRACT_OWNER)) ERR_TRANSFER_FAILED)
        (unwrap! (as-contract (stx-transfer? creator-royalty tx-sender (get creator item))) ERR_TRANSFER_FAILED)
        (map-set fee-balances 
          { recipient: CONTRACT_OWNER }
          { balance: (+ (default-to u0 (get balance (map-get? fee-balances { recipient: CONTRACT_OWNER }))) marketplace-fee) }
        )
        (map-set fee-balances 
          { recipient: (get creator item) }
          { balance: (+ (default-to u0 (get balance (map-get? fee-balances { recipient: (get creator item) }))) creator-royalty) }
        )
        (let ((winner-balance (default-to u0 (get balance (map-get? item-balances { owner: winner, item-id: (get item-id auction) })))))
          (map-set item-balances 
            { owner: winner, item-id: (get item-id auction) }
            { balance: (+ winner-balance (get amount auction)) }
          )
        )
      )
      (let ((seller-balance (default-to u0 (get balance (map-get? item-balances { owner: (get seller auction), item-id: (get item-id auction) })))))
        (map-set item-balances 
          { owner: (get seller auction), item-id: (get item-id auction) }
          { balance: (+ seller-balance (get amount auction)) }
        )
      )
    )
    (map-set auctions 
      { auction-id: auction-id }
      (merge auction { active: false })
    )
    (ok true)
  )
)

(define-public (batch-transfer (from principal) (to principal) (transfers (list 10 {item-id: uint, amount: uint})))
  (get result (fold check-and-transfer-helper transfers {from: from, to: to, result: (ok true)}))
)

(define-private (check-and-transfer-helper (transfer-data {item-id: uint, amount: uint}) (accumulator {from: principal, to: principal, result: (response bool uint)}))
  (match (get result accumulator)
    success (merge accumulator {result: (transfer (get from accumulator) (get to accumulator) (get item-id transfer-data) (get amount transfer-data))})
    error accumulator
  )
)

(define-public (batch-approve (operator principal) (approvals (list 10 {item-id: uint, approved: bool})))
  (get result (fold check-and-approve-helper approvals {operator: operator, result: (ok true)}))
)

(define-private (check-and-approve-helper (approval-data {item-id: uint, approved: bool}) (accumulator {operator: principal, result: (response bool uint)}))
  (match (get result accumulator)
    success (merge accumulator {result: (set-approval (get operator accumulator) (get item-id approval-data) (get approved approval-data))})
    error accumulator
  )
)

(define-public (batch-mint (item-id uint) (recipients (list 10 {recipient: principal, amount: uint})))
  (let ((item (unwrap! (map-get? game-items { item-id: item-id }) ERR_ITEM_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get creator item)) ERR_NOT_AUTHORIZED)
    (get result (fold check-and-mint-helper recipients {item-id: item-id, result: (ok true)}))
  )
)

(define-private (check-and-mint-helper (mint-data {recipient: principal, amount: uint}) (accumulator {item-id: uint, result: (response bool uint)}))
  (match (get result accumulator)
    success (merge accumulator {result: (mint-additional (get item-id accumulator) (get amount mint-data) (get recipient mint-data))})
    error accumulator
  )
)

(define-public (propose-trade (proposed-item-id uint) (proposed-amount uint) (requested-item-id uint) (requested-amount uint) (counterparty principal) (duration uint))
  (let ((trade-id (var-get next-trade-id))
        (proposer-balance (default-to u0 (get balance (map-get? item-balances { owner: tx-sender, item-id: proposed-item-id })))))
    (asserts! (is-some (map-get? game-items { item-id: proposed-item-id })) ERR_ITEM_NOT_FOUND)
    (asserts! (is-some (map-get? game-items { item-id: requested-item-id })) ERR_ITEM_NOT_FOUND)
    (asserts! (>= proposer-balance proposed-amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> proposed-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> requested-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> duration u0) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq tx-sender counterparty)) ERR_SELF_TRADE)
    (map-set item-balances 
      { owner: tx-sender, item-id: proposed-item-id }
      { balance: (- proposer-balance proposed-amount) }
    )
    (map-set trades 
      { trade-id: trade-id }
      { 
        proposer: tx-sender,
        proposed-item-id: proposed-item-id,
        proposed-amount: proposed-amount,
        requested-item-id: requested-item-id,
        requested-amount: requested-amount,
        counterparty: counterparty,
        expiry-block: (+ stacks-block-height duration),
        active: true
      }
    )
    (var-set next-trade-id (+ trade-id u1))
    (ok trade-id)
  )
)

(define-public (accept-trade (trade-id uint))
  (let ((trade (unwrap! (map-get? trades { trade-id: trade-id }) ERR_TRADE_NOT_FOUND)))
    (asserts! (get active trade) ERR_TRADE_EXPIRED)
    (asserts! (< stacks-block-height (get expiry-block trade)) ERR_TRADE_EXPIRED)
    (asserts! (is-eq tx-sender (get counterparty trade)) ERR_NOT_AUTHORIZED)
    (let ((counterparty-balance (default-to u0 (get balance (map-get? item-balances { owner: tx-sender, item-id: (get requested-item-id trade) }))))
          (proposer-requested-balance (default-to u0 (get balance (map-get? item-balances { owner: (get proposer trade), item-id: (get requested-item-id trade) }))))
          (proposer-balance (default-to u0 (get balance (map-get? item-balances { owner: (get proposer trade), item-id: (get proposed-item-id trade) })))))
      (asserts! (>= counterparty-balance (get requested-amount trade)) ERR_INSUFFICIENT_BALANCE)
      (map-set item-balances 
        { owner: tx-sender, item-id: (get requested-item-id trade) }
        { balance: (- counterparty-balance (get requested-amount trade)) }
      )
      (map-set item-balances 
        { owner: (get proposer trade), item-id: (get requested-item-id trade) }
        { balance: (+ proposer-requested-balance (get requested-amount trade)) }
      )
      (map-set item-balances 
        { owner: tx-sender, item-id: (get proposed-item-id trade) }
        { balance: (+ (default-to u0 (get balance (map-get? item-balances { owner: tx-sender, item-id: (get proposed-item-id trade) }))) (get proposed-amount trade)) }
      )
      (map-set trades 
        { trade-id: trade-id }
        (merge trade { active: false })
      )
      (ok true)
    )
  )
)

(define-public (cancel-trade (trade-id uint))
  (let ((trade (unwrap! (map-get? trades { trade-id: trade-id }) ERR_TRADE_NOT_FOUND)))
    (asserts! (get active trade) ERR_TRADE_EXPIRED)
    (asserts! (or (is-eq tx-sender (get proposer trade)) (>= stacks-block-height (get expiry-block trade))) ERR_NOT_AUTHORIZED)
    (let ((proposer-balance (default-to u0 (get balance (map-get? item-balances { owner: (get proposer trade), item-id: (get proposed-item-id trade) })))))
      (map-set item-balances 
        { owner: (get proposer trade), item-id: (get proposed-item-id trade) }
        { balance: (+ proposer-balance (get proposed-amount trade)) }
      )
      (map-set trades 
        { trade-id: trade-id }
        (merge trade { active: false })
      )
      (ok true)
    )
  )
)

(define-public (set-marketplace-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (<= new-rate u1000) ERR_INVALID_FEE)
    (var-set marketplace-fee-rate new-rate)
    (ok true)
  )
)

(define-public (set-creator-royalty-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (<= new-rate u2000) ERR_INVALID_FEE)
    (var-set creator-royalty-rate new-rate)
    (ok true)
  )
)

(define-public (withdraw-fees (amount uint))
  (let ((current-balance (default-to u0 (get balance (map-get? fee-balances { recipient: tx-sender })))))
    (asserts! (>= current-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (map-set fee-balances 
      { recipient: tx-sender }
      { balance: (- current-balance amount) }
    )
    (unwrap! (stx-transfer? amount (as-contract tx-sender) tx-sender) ERR_TRANSFER_FAILED)
    (ok true)
  )
)

(define-public (calculate-fees (sale-price uint))
  (let ((marketplace-fee (/ (* sale-price (var-get marketplace-fee-rate)) u10000))
        (creator-royalty (/ (* sale-price (var-get creator-royalty-rate)) u10000)))
    (ok {
      marketplace-fee: marketplace-fee,
      creator-royalty: creator-royalty,
      seller-amount: (- (- sale-price marketplace-fee) creator-royalty)
    })
  )
)

(define-public (create-listing (item-id uint) (amount uint) (price uint))
  (let ((listing-id (var-get next-listing-id))
        (seller-balance (default-to u0 (get balance (map-get? item-balances { owner: tx-sender, item-id: item-id })))))
    (asserts! (is-some (map-get? game-items { item-id: item-id })) ERR_ITEM_NOT_FOUND)
    (asserts! (>= seller-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> price u0) ERR_INVALID_AMOUNT)
    (map-set item-balances 
      { owner: tx-sender, item-id: item-id }
      { balance: (- seller-balance amount) }
    )
    (map-set listings 
      { listing-id: listing-id }
      { 
        item-id: item-id,
        seller: tx-sender,
        amount: amount,
        price: price,
        active: true
      }
    )
    (var-set next-listing-id (+ listing-id u1))
    (ok listing-id)
  )
)

(define-public (purchase-listing (listing-id uint))
  (let ((listing (unwrap! (map-get? listings { listing-id: listing-id }) ERR_LISTING_NOT_FOUND)))
    (asserts! (get active listing) ERR_LISTING_INACTIVE)
    (asserts! (not (is-eq tx-sender (get seller listing))) ERR_SELF_PURCHASE)
    (let ((item (unwrap! (map-get? game-items { item-id: (get item-id listing) }) ERR_ITEM_NOT_FOUND))
          (sale-price (get price listing))
          (marketplace-fee (/ (* sale-price (var-get marketplace-fee-rate)) u10000))
          (creator-royalty (/ (* sale-price (var-get creator-royalty-rate)) u10000))
          (seller-amount (- (- sale-price marketplace-fee) creator-royalty)))
      (unwrap! (stx-transfer? sale-price tx-sender (as-contract tx-sender)) ERR_TRANSFER_FAILED)
      (unwrap! (as-contract (stx-transfer? seller-amount tx-sender (get seller listing))) ERR_TRANSFER_FAILED)
      (unwrap! (as-contract (stx-transfer? marketplace-fee tx-sender CONTRACT_OWNER)) ERR_TRANSFER_FAILED)
      (unwrap! (as-contract (stx-transfer? creator-royalty tx-sender (get creator item))) ERR_TRANSFER_FAILED)
      (map-set fee-balances 
        { recipient: CONTRACT_OWNER }
        { balance: (+ (default-to u0 (get balance (map-get? fee-balances { recipient: CONTRACT_OWNER }))) marketplace-fee) }
      )
      (map-set fee-balances 
        { recipient: (get creator item) }
        { balance: (+ (default-to u0 (get balance (map-get? fee-balances { recipient: (get creator item) }))) creator-royalty) }
      )
      (let ((buyer-balance (default-to u0 (get balance (map-get? item-balances { owner: tx-sender, item-id: (get item-id listing) })))))
        (map-set item-balances 
          { owner: tx-sender, item-id: (get item-id listing) }
          { balance: (+ buyer-balance (get amount listing)) }
        )
      )
      (map-set listings 
        { listing-id: listing-id }
        (merge listing { active: false })
      )
      (ok true)
    )
  )
)

(define-public (cancel-listing (listing-id uint))
  (let ((listing (unwrap! (map-get? listings { listing-id: listing-id }) ERR_LISTING_NOT_FOUND)))
    (asserts! (get active listing) ERR_LISTING_INACTIVE)
    (asserts! (is-eq tx-sender (get seller listing)) ERR_NOT_AUTHORIZED)
    (let ((seller-balance (default-to u0 (get balance (map-get? item-balances { owner: (get seller listing), item-id: (get item-id listing) })))))
      (map-set item-balances 
        { owner: (get seller listing), item-id: (get item-id listing) }
        { balance: (+ seller-balance (get amount listing)) }
      )
      (map-set listings 
        { listing-id: listing-id }
        (merge listing { active: false })
      )
      (ok true)
    )
  )
)

(define-public (update-listing-price (listing-id uint) (new-price uint))
  (let ((listing (unwrap! (map-get? listings { listing-id: listing-id }) ERR_LISTING_NOT_FOUND)))
    (asserts! (get active listing) ERR_LISTING_INACTIVE)
    (asserts! (is-eq tx-sender (get seller listing)) ERR_NOT_AUTHORIZED)
    (asserts! (> new-price u0) ERR_INVALID_AMOUNT)
    (map-set listings 
      { listing-id: listing-id }
      (merge listing { price: new-price })
    )
    (ok true)
  )
)

(define-public (create-offer (item-id uint) (amount uint) (price uint) (duration uint))
  (let ((offer-id (var-get next-offer-id)))
    (asserts! (is-some (map-get? game-items { item-id: item-id })) ERR_ITEM_NOT_FOUND)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> price u0) ERR_INVALID_AMOUNT)
    (asserts! (> duration u0) ERR_INVALID_AMOUNT)
    (unwrap! (stx-transfer? price tx-sender (as-contract tx-sender)) ERR_TRANSFER_FAILED)
    (map-set offers 
      { offer-id: offer-id }
      { 
        item-id: item-id,
        buyer: tx-sender,
        amount: amount,
        price: price,
        expiry-block: (+ stacks-block-height duration),
        active: true
      }
    )
    (var-set next-offer-id (+ offer-id u1))
    (ok offer-id)
  )
)

(define-public (accept-offer (offer-id uint))
  (let ((offer (unwrap! (map-get? offers { offer-id: offer-id }) ERR_OFFER_NOT_FOUND)))
    (asserts! (get active offer) ERR_OFFER_INACTIVE)
    (asserts! (< stacks-block-height (get expiry-block offer)) ERR_OFFER_EXPIRED)
    (let ((seller tx-sender)
          (seller-balance (default-to u0 (get balance (map-get? item-balances { owner: tx-sender, item-id: (get item-id offer) }))))
          (item (unwrap! (map-get? game-items { item-id: (get item-id offer) }) ERR_ITEM_NOT_FOUND))
          (sale-price (get price offer))
          (marketplace-fee (/ (* sale-price (var-get marketplace-fee-rate)) u10000))
          (creator-royalty (/ (* sale-price (var-get creator-royalty-rate)) u10000))
          (seller-amount (- (- sale-price marketplace-fee) creator-royalty)))
      (asserts! (>= seller-balance (get amount offer)) ERR_INSUFFICIENT_BALANCE)
      (map-set item-balances 
        { owner: seller, item-id: (get item-id offer) }
        { balance: (- seller-balance (get amount offer)) }
      )
      (unwrap! (as-contract (stx-transfer? seller-amount tx-sender seller)) ERR_TRANSFER_FAILED)
      (unwrap! (as-contract (stx-transfer? marketplace-fee tx-sender CONTRACT_OWNER)) ERR_TRANSFER_FAILED)
      (unwrap! (as-contract (stx-transfer? creator-royalty tx-sender (get creator item))) ERR_TRANSFER_FAILED)
      (map-set fee-balances 
        { recipient: CONTRACT_OWNER }
        { balance: (+ (default-to u0 (get balance (map-get? fee-balances { recipient: CONTRACT_OWNER }))) marketplace-fee) }
      )
      (map-set fee-balances 
        { recipient: (get creator item) }
        { balance: (+ (default-to u0 (get balance (map-get? fee-balances { recipient: (get creator item) }))) creator-royalty) }
      )
      (let ((buyer-balance (default-to u0 (get balance (map-get? item-balances { owner: (get buyer offer), item-id: (get item-id offer) })))))
        (map-set item-balances 
          { owner: (get buyer offer), item-id: (get item-id offer) }
          { balance: (+ buyer-balance (get amount offer)) }
        )
      )
      (map-set offers 
        { offer-id: offer-id }
        (merge offer { active: false })
      )
      (ok true)
    )
  )
)

(define-public (cancel-offer (offer-id uint))
  (let ((offer (unwrap! (map-get? offers { offer-id: offer-id }) ERR_OFFER_NOT_FOUND)))
    (asserts! (get active offer) ERR_OFFER_INACTIVE)
    (asserts! (or (is-eq tx-sender (get buyer offer)) (>= stacks-block-height (get expiry-block offer))) ERR_NOT_AUTHORIZED)
    (map-set offers 
      { offer-id: offer-id }
      (merge offer { active: false })
    )
    (unwrap! (as-contract (stx-transfer? (get price offer) tx-sender (get buyer offer))) ERR_TRANSFER_FAILED)
    (ok true)
  )
)

(define-read-only (get-item (item-id uint))
  (map-get? game-items { item-id: item-id })
)

(define-read-only (get-balance (owner principal) (item-id uint))
  (default-to u0 (get balance (map-get? item-balances { owner: owner, item-id: item-id })))
)

(define-read-only (is-approved (owner principal) (operator principal) (item-id uint))
  (default-to false (get approved (map-get? item-approvals { owner: owner, operator: operator, item-id: item-id })))
)

(define-read-only (get-auction (auction-id uint))
  (map-get? auctions { auction-id: auction-id })
)

(define-read-only (get-next-item-id)
  (var-get next-item-id)
)

(define-read-only (get-next-auction-id)
  (var-get next-auction-id)
)

(define-read-only (get-trade (trade-id uint))
  (map-get? trades { trade-id: trade-id })
)

(define-read-only (get-next-trade-id)
  (var-get next-trade-id)
)

(define-read-only (is-trade-active (trade-id uint))
  (match (map-get? trades { trade-id: trade-id })
    trade (and (get active trade) (< stacks-block-height (get expiry-block trade)))
    false
  )
)

(define-read-only (get-fee-balance (recipient principal))
  (default-to u0 (get balance (map-get? fee-balances { recipient: recipient })))
)

(define-read-only (get-marketplace-fee-rate)
  (var-get marketplace-fee-rate)
)

(define-read-only (get-creator-royalty-rate)
  (var-get creator-royalty-rate)
)

(define-read-only (get-listing (listing-id uint))
  (map-get? listings { listing-id: listing-id })
)

(define-read-only (get-next-listing-id)
  (var-get next-listing-id)
)

(define-read-only (is-listing-active (listing-id uint))
  (match (map-get? listings { listing-id: listing-id })
    listing (get active listing)
    false
  )
)

(define-read-only (get-offer (offer-id uint))
  (map-get? offers { offer-id: offer-id })
)

(define-read-only (get-next-offer-id)
  (var-get next-offer-id)
)

(define-read-only (is-offer-active (offer-id uint))
  (match (map-get? offers { offer-id: offer-id })
    offer (and (get active offer) (< stacks-block-height (get expiry-block offer)))
    false
  )
)

(define-read-only (get-balances-batch (owner principal) (item-ids (list 10 uint)))
  (map get-balance-for-owner item-ids)
)

(define-private (get-balance-for-owner (item-id uint))
  {item-id: item-id, balance: (get-balance tx-sender item-id)}
)

(define-read-only (is-auction-active (auction-id uint))
  (match (map-get? auctions { auction-id: auction-id })
    auction (and (get active auction) (< stacks-block-height (get end-block auction)))
    false
  )
)


(define-private (max-helper (a uint) (b uint))
  (if (>= a b) a b)
)
