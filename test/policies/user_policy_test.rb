require 'test_helper'

class UserPolicyTest < ActiveSupport::TestCase
  include FactoryBot::Syntax::Methods

  test 'technical administrators manage users' do
    policy = UserPolicy.new(build(:user, is_technical_admin: true), User)

    %i[index? create? update? destroy?].each { |action| assert policy.public_send(action) }
  end

  test 'functional administrators can list but cannot change users' do
    policy = UserPolicy.new(build(:user, is_technical_admin: false, is_functional_admin: true), User)

    assert policy.index?
    %i[create? update? destroy?].each { |action| assert_not policy.public_send(action) }
  end

  test 'ordinary users cannot manage users' do
    policy = UserPolicy.new(build(:user, is_technical_admin: false, is_functional_admin: false), User)

    %i[index? create? update? destroy?].each { |action| assert_not policy.public_send(action) }
  end
end
