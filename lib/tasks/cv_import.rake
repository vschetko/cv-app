namespace :cv do
  desc "Copy the Base CV from db/seeds/cv.yml into the database, for each section not imported before"
  task import: :environment do
    imported = BaseCv::Import.call
    puts imported.any? ? "Imported #{imported.to_sentence} from db/seeds/cv.yml" : "Nothing to import: the Base CV is in the database"
  end
end
