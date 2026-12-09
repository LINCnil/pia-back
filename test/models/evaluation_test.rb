require 'test_helper'

class EvaluationTest < ActiveSupport::TestCase
  include FactoryBot::Syntax::Methods
  include ActionMailer::TestHelper

  setup do
    @mailer_defaults = ApplicationMailer.default_params
    ApplicationMailer.default from: 'noreply@example.com'
  end

  teardown do
    ApplicationMailer.default_params = @mailer_defaults
  end

  test "should be valid with valid attributes" do
    evaluation = build(:evaluation)
    assert evaluation.valid?
  end

  test "should belong to pia" do
    evaluation = create(:evaluation)
    assert_instance_of Pia, evaluation.pia
  end

  test "should require reference_to" do
    evaluation = build(:evaluation, reference_to: nil)
    assert_not evaluation.valid?
    assert_includes evaluation.errors[:reference_to], "can't be blank"
  end

  test "should sanitize action_plan_comment after initialize" do
    evaluation = Evaluation.new(action_plan_comment: '<script>alert("xss")</script>Hello')
    assert_not_includes evaluation.action_plan_comment, '<script>'
  end

  test "should sanitize evaluation_comment after initialize" do
    evaluation = Evaluation.new(evaluation_comment: '<script>alert("xss")</script>Hello')
    assert_not_includes evaluation.evaluation_comment, '<script>'
  end

  test "should have evaluation_infos accessor" do
    evaluation = build(:evaluation)
    evaluation.evaluation_infos = { 'test' => 'value' }
    assert_equal({ 'test' => 'value' }, evaluation.evaluation_infos)
  end

  test 'emails evaluator only when the requested section is ready' do
    pia = create(:pia)
    evaluator = create(:user)
    create(:user_pia, pia: pia, user: evaluator, role: :evaluator)
    evaluation = build(:evaluation, pia: pia, reference_to: '1.2.3')

    evaluation.evaluation_infos = { 'evaluation_mode' => 'question', 'questions' => [{ 'id' => 4 }] }
    assert_no_emails { evaluation.email_for_evaluation! }

    evaluation.evaluation_infos = { 'evaluation_mode' => 'question', 'questions' => [{ 'id' => 3 }] }
    assert_emails(1) { evaluation.email_for_evaluation! }
    assert_equal [evaluator.email], ActionMailer::Base.deliveries.last.to
    assert_includes ActionMailer::Base.deliveries.last.body.to_s, pia.name

    pia.user_pias.delete_all
    assert_no_emails { evaluation.email_for_evaluation! }
  end

  test 'emails validator only for validated matching sections or measures' do
    pia = create(:pia)
    validator = create(:user)
    create(:user_pia, pia: pia, user: validator, role: :validator)
    evaluation = build(:evaluation, pia: pia, reference_to: '1.2.3', global_status: 0)
    evaluation.evaluation_infos = { 'evaluation_mode' => 'item' }

    assert_no_emails { evaluation.email_for_validation! }
    evaluation.global_status = 2
    assert_emails(1) { evaluation.email_for_validation! }
    assert_equal [validator.email], ActionMailer::Base.deliveries.last.to

    evaluation.evaluation_infos = { 'evaluation_mode' => 'question', 'questions' => [{ 'id' => 4 }] }
    assert_no_emails { evaluation.email_for_validation! }
    evaluation.evaluation_infos['is_measure'] = true
    assert_emails(1) { evaluation.email_for_validation! }
  end
end
