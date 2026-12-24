# frozen_string_literal: true

RSpec.describe DiscourseCosmeticsStore::PenaltyNotification do
  fab!(:user)

  before do
    enable_current_plugin
    expect(DiscourseCosmeticsStore.install_notification_types!).to eq(true)
  end

  def deliver(idempotency_key: "wf_orbs:penalty:#{user.id}", amount: 30, balance_after: 70)
    described_class.deliver(
      user: user,
      amount: amount,
      reason: "违反社区规则",
      balance_after: balance_after,
      idempotency_key: idempotency_key,
    )
  end

  def described_type
    DiscourseCosmeticsStore::PENALTY_NOTIFICATION_TYPE
  end

  def penalty_notifications
    Notification.where(user_id: user.id, notification_type: described_type)
  end

  it "creates one native unread notification carrying the penalty details" do
    notification = deliver

    expect(notification).to be_persisted
    expect(notification.user_id).to eq(user.id)
    expect(notification.notification_type).to eq(described_type)
    expect(notification.read).to eq(false)
    expect(notification.topic_id).to be_nil
    expect(notification.data_hash).to include(
      "amount" => 30,
      "reason" => "违反社区规则",
      "balance_after" => 70,
      "idempotency_key" => "wf_orbs:penalty:#{user.id}",
    )
    expect(penalty_notifications.count).to eq(1)
  end

  it "asks the notification not to send an email" do
    notification = deliver

    expect(notification.skip_send_email).to eq(true)
  end

  it "is idempotent when the same penalty is delivered twice" do
    2.times { deliver }

    expect(penalty_notifications.count).to eq(1)
  end

  it "creates a separate notification for a different penalty" do
    deliver(idempotency_key: "wf_orbs:penalty:a")
    deliver(idempotency_key: "wf_orbs:penalty:b")

    expect(penalty_notifications.count).to eq(2)
  end

  it "never raises when notification persistence fails after the Orbs moved" do
    allow(Notification).to receive(:find_or_initialize_by).and_raise(
      StandardError,
      "notification unavailable",
    )

    result = nil
    expect { result = deliver }.not_to raise_error

    expect(result).to be_nil
  end
end
