require 'test_helper'

class PiaPolicyTest < ActiveSupport::TestCase
  include FactoryBot::Syntax::Methods

  test 'functional administrators can manage pias and see all records' do
    user = create(:user, is_functional_admin: true)
    pia = create(:pia)
    policy = PiaPolicy.new(user, pia)

    %i[index? show? example? create? update? destroy? duplicate? import?].each do |action|
      assert policy.public_send(action), action.to_s
    end
    assert_includes PiaPolicy::Scope.new(user, Pia).resolve, pia
  end

  test 'ordinary users see only associated or example pias and cannot manage them' do
    user = create(:user, is_functional_admin: false)
    own = create(:pia)
    other = create(:pia)
    example = create(:pia, is_example: 1)
    create(:user_pia, pia: own, user: user)
    policy = PiaPolicy.new(user, own)

    assert policy.index?
    assert policy.example?
    assert policy.show?
    assert PiaPolicy.new(user, example).show?
    assert_not PiaPolicy.new(user, other).show?
    %i[create? update? destroy? duplicate? import?].each { |action| assert_not policy.public_send(action) }
    assert_equal [own], PiaPolicy::Scope.new(user, Pia).resolve.to_a
  end

  test 'anonymous users cannot list or create pias' do
    policy = PiaPolicy.new(nil, Pia)

    assert_not policy.index?
    assert_not policy.example?
    assert_not policy.create?
    assert_not PiaPolicy.new(nil, create(:pia, is_example: 1)).show?
    assert_empty PiaPolicy::Scope.new(nil, Pia).resolve
  end
end
