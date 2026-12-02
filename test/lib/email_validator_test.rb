require 'test_helper'

class EmailValidatorTest < ActiveSupport::TestCase
  # Domains allowed for basic sign-in
  BASIC_ALLOWED_DOMAINS = %w[
    digital.cabinet-office.gov.uk
    cabinetoffice.gov.uk
    gpa.gov.uk
    ipa.gov.uk
    softwire.com
    fidusinfosec.com
    cyberis.com
    pentestpartners.com
    ibca.org.uk
    nista.gov.uk
    onegov.gov.uk
    opmc.gov.uk
    gca.gov.uk
  ].freeze

  # A subset of domains with advanced permissions to manage other users
  ADVANCED_ALLOWED_DOMAINS = %w[
    digital.cabinet-office.gov.uk
    cabinetoffice.gov.uk
    gpa.gov.uk
    ipa.gov.uk
    ibca.org.uk
    nista.gov.uk
    onegov.gov.uk
    opmc.gov.uk
    gca.gov.uk
  ].freeze

  # Domains that can be requested for a gds-users account (allowed_emails_regexp).
  # At the moment this is the same as BASIC_ALLOWED_DOMAINS. If the two diverge replace this with its own list of domains.
  GDS_USERS_REQUESTABLE_DOMAINS = BASIC_ALLOWED_DOMAINS

  BASIC_ONLY_DOMAINS = BASIC_ALLOWED_DOMAINS - ADVANCED_ALLOWED_DOMAINS
  DISALLOWED_DOMAIN = 'example.com'.freeze

  test 'email_is_allowed_basic? correctly validates domains for sign-in' do
    BASIC_ALLOWED_DOMAINS.each do |domain|
      email = "fname.lname@#{domain}"
      assert EmailValidator.email_is_allowed_basic?(email), "Expected #{domain} to be allowed for basic sign-in."
    end

    email = "fname.lname@#{DISALLOWED_DOMAIN}"
    assert_not EmailValidator.email_is_allowed_basic?(email), "Expected #{DISALLOWED_DOMAIN} to be denied for basic sign-in."
  end

  test 'email_is_allowed_advanced? correctly validates domains for user management' do
    ADVANCED_ALLOWED_DOMAINS.each do |domain|
      email = "fname.lname@#{domain}"
      assert EmailValidator.email_is_allowed_advanced?(email), "Expected #{domain} to be allowed for user management."
    end

    (BASIC_ONLY_DOMAINS + [DISALLOWED_DOMAIN]).each do |domain|
      email = "fname.lname@#{domain}"
      assert_not EmailValidator.email_is_allowed_advanced?(email), "Expected #{domain} to be denied for user management."
    end
  end

  test 'allowed_emails_regexp matches all valid email patterns and rejects invalid ones' do
    GDS_USERS_REQUESTABLE_DOMAINS.each do |domain|
      assert_match EmailValidator.allowed_emails_regexp, "fname.lname@#{domain}"
      assert_match EmailValidator.allowed_emails_regexp, "fname.lname123@#{domain}"
    end

    assert_no_match EmailValidator.allowed_emails_regexp, "fname.lname@#{DISALLOWED_DOMAIN}"
  end

  test 'mixed list of valid emails are matched by the allowed emails regexp' do
    emails = GDS_USERS_REQUESTABLE_DOMAINS.map { |domain| "test.user@#{domain}" }.join(",\n")
    assert_match EmailValidator.allowed_emails_regexp, emails
  end

  # Reads the email validator source so that adding a domain there fails these tests
  # until the lists at the top of this file are updated too.
  VALIDATOR_SOURCE = File.read(Rails.root.join('app/lib/email_validator.rb')).freeze

  def source_for_method(name)
    VALIDATOR_SOURCE[/def self\.#{Regexp.escape(name)}.*?^  end$/m]
  end

  def domains_in_end_with_checks(method_name)
    source_for_method(method_name).scan(/end_with\? '@([^']+)'/).flatten
  end

  test 'basic allowed domains in the code match the domains in this test' do
    assert_equal BASIC_ALLOWED_DOMAINS.sort, domains_in_end_with_checks('email_is_allowed_basic?').sort,
      'email_is_allowed_basic? differs from BASIC_ALLOWED_DOMAINS, update the test.'
  end

  test 'advanced allowed domains in the code match the domains in this test' do
    assert_equal ADVANCED_ALLOWED_DOMAINS.sort, domains_in_end_with_checks('email_is_allowed_advanced?').sort,
      'email_is_allowed_advanced? differs from ADVANCED_ALLOWED_DOMAINS, update the test.'
  end

  test 'allowed_emails_regexp domains in the code match the domains in this test' do
    regexp_domains = source_for_method('allowed_emails_regexp').scan(/@([^,]+?),\?\\s\*/).flatten.map { |d| d.gsub('\\.', '.') }
    assert_equal GDS_USERS_REQUESTABLE_DOMAINS.sort, regexp_domains.sort,
      'allowed_emails_regexp differs from GDS_USERS_REQUESTABLE_DOMAINS, update the test.'
  end

  test "If ENV['RESTRICT_LOGIN_EMAIL_ADDRESSES_TO'] is set then only allow the specified emails to login" do
    allowed_address = 'allowed.person@digital.cabinet-office.gov.uk'
    disallowed_address = 'notallowed.person@digital.cabinet-office.gov.uk'

    assert EmailValidator.email_is_allowed_basic?(allowed_address)
    assert EmailValidator.email_is_allowed_basic?(disallowed_address)
    assert EmailValidator.email_is_allowed_advanced?(allowed_address)
    assert EmailValidator.email_is_allowed_advanced?(disallowed_address)

    ENV['RESTRICT_LOGIN_EMAIL_ADDRESSES_TO'] = " "
    assert EmailValidator.email_is_allowed_basic?(allowed_address)
    assert EmailValidator.email_is_allowed_basic?(disallowed_address)

    ENV['RESTRICT_LOGIN_EMAIL_ADDRESSES_TO'] = allowed_address
    assert EmailValidator.email_is_allowed_basic?(allowed_address)
    assert_not EmailValidator.email_is_allowed_basic?(disallowed_address)
    assert EmailValidator.email_is_allowed_advanced?(allowed_address)
    assert_not EmailValidator.email_is_allowed_advanced?(disallowed_address)

  ensure
    ENV.delete('RESTRICT_LOGIN_EMAIL_ADDRESSES_TO')
  end
end
