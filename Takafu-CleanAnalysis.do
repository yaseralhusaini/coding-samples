********************************************************************************
* Takafu Equal Opportunity Index — Data Cleaning & Analysis Sample Code for Proof of Work
* 
* This file is a sample of STATA code written for the Takafu Equal Opportunity
* Index (2022), Saudi Arabia's first private-sector gender parity index,
* commissioned by Alnahda Society and conducted in partnership with Alwathba
* Consultancy. The index measured gender equality across 57 companies and 985
* workers using national GOSI administrative data and two primary survey
* instruments (HR and Employee).
*
* The sample code covers five stages:
*   1. HR Survey cleaning and preparation
*   2. Employee Survey cleaning and preparation
*   3. Summary table generation
*   4. Scorecard data cleaning
*   5. Scorecard analysis and export
*   6. Employee data de-identification
*
* Global path macros are defined in a separate master do-file and must
* be set before running this script.
********************************************************************************


********************************************************************************
* SECTION 1: CLEAN HR SURVEY DATA
********************************************************************************

global temp_dta = "$path/2020_HR Survey/Temporary data" // this folder is removed after cleaning the data 
capture mkdir "$temp_dta" // to create the directory in your workspace

**************************
* Merge all qualtrics data
**************************

* (1) read all xlsx files extracted from qualtrics
cd "$hr_raw"
local filelist: dir "." files "*.xlsx", respectcase
di `filelist'
local num=0

* (2) convert .xlsx to .dta
foreach file of local filelist {
	import excel "`file'", allstring firstrow clear
	drop in 1
	tempfile file`++num'
	save "$temp_dta/`num'.dta", replace
}

* (3) one company filled 2 surveys, one up to question 39, and another starting from question 40 until the end. The data of this company is cleaned seperatly

* (3.1) save the first partial response as a dta file
import excel "$hr_raw/JIPCO/2021+Employer+(HR)+Survey-+Takafu+-+Al+Juffali+Group_August+17,+2021_00.27.xlsx", allstring firstrow clear
drop in 1
tempfile file`++num'
keep if ResponseId=="R_5nIgcCcsjVWSVFf"
drop EndDate Q40_1_1 - Q77 // drop these variables as they are empty in this record
save "$temp_dta/`num'_1.dta", replace

* (3.2) save the second partial response as a dta file
import excel "$hr_raw/JIPCO/2021+Employer+(HR)+Survey-+Takafu+-+JIPCO+-+Partial_August+17,+2021_00.32.xlsx", allstring firstrow clear
drop in 1
keep if ResponseId=="R_1qVh2sVAqfNNo6q"
drop StartDate Status IPAddress RecordedDate RecipientLastName RecipientFirstName RecipientEmail ExternalReference LocationLatitude LocationLongitude DistributionChannel UserLanguage 
replace ResponseId="R_5nIgcCcsjVWSVFf" if ResponseId=="R_1qVh2sVAqfNNo6q"
save "$temp_dta/`num'_2.dta", replace

* (3.3) collaps the two partial responses
use "$temp_dta/`num'_1.dta", clear 
append using "$temp_dta/`num'_2.dta"
destring Durationinseconds, replace
collapse (first) StartDate (firstnm) RecordedDate Status Company IPAddress ResponseId RecipientLastName RecipientFirstName RecipientEmail ExternalReference LocationLatitude LocationLongitude DistributionChannel UserLanguage (first) Consent Q1-Q39_4_TEXT (last) EndDate Progress Finished Q40_1_1 - Q77 (sum) Durationinseconds
tostring Durationinseconds, replace
save "$temp_dta/`num'.dta", replace


* (4) another company filled 2 surveys, and left some empty. Empty questions were refilled in a seprate survey. The data of this company is cleaned seperatly

* (4.1) save the first partial response as a dta file
import excel "$hr_raw/PepsiCo/2021+Employer+%28HR%29+Survey-+Takafu+-+PepsiCo_October+6%2C+2021_06.51.xlsx", allstring firstrow clear
drop in 1
tempfile file`++num'
keep if ResponseId=="R_2tM5zFVY8167Fh6"
drop EndDate Q36_1_1-Q37_2_2 Q46_1_1-Q46_4_4 Q47_1_1-Q47_4_4 Q50_1_1-Q50_2_2 // drop these variables as they are empty in this record
save "$temp_dta/`num'_1.dta", replace

* (4.2) save the second partial response as a dta file
import excel "$hr_raw/PepsiCo/2021+Employer+%28HR%29+Survey-+Takafu+-+PepsiCo+2_October+12%2C+2021_05.51.xlsx", allstring firstrow clear
drop in 1
keep if ResponseId=="R_BWAdbG8fbKdphjb"  // this is still empty
drop StartDate Status IPAddress RecordedDate RecipientLastName-BE
replace ResponseId="R_2tM5zFVY8167Fh6" if ResponseId=="R_BWAdbG8fbKdphjb"  // this is still empty
save "$temp_dta/`num'_2.dta", replace

* (4.3) collaps the two partial responses
use "$temp_dta/`num'_1.dta", clear 
append using "$temp_dta/`num'_2.dta"
destring Durationinseconds, replace
ds Durationinseconds, not 
// di `r(varlist)'
collapse (firstnm) `r(varlist)' (sum) Durationinseconds
tostring Durationinseconds, replace
save "$temp_dta/`num'.dta", replace

* (5) appeand all dta files
use "$temp_dta/1.dta", clear
forvalues i = 2/`num' {
	append using "$temp_dta/`i'.dta" 
}

rename Company surveyname
label var surveyname "Qualtrics survey name"
isid ResponseId
save "$temp_dta/qualtrics_surveys.dta", replace


********************************************
* Merge company names with qualtrics surveys
********************************************

* (1) import manually linked company names with qualtrics id
import excel "$hr/hr_id.xlsx", sheet("Sheet1") firstrow clear
keep ResponseId Company ScorecardRequested PartnerofAlnahda // keep esential variables

* (2) drop companies that is going to do the survey soon
drop if ResponseId==""

* (2) merge with qualtrics responses
merge 1:1 ResponseId using "$temp_dta/qualtrics_surveys.dta"
assert _merge != 2
drop _merge

save "$temp_dta/linked.dta", replace


******************************
* Add verification of policies
******************************

// export excel id example_* using "/Users/alnahda/Desktop/Alnahda/Takafu/Data/Round 2-2020/2020_HR Survey/policies.xlsx", firstrow(variables) replace

* (1) import manually verified policies with qualtrics id
import excel "/Users/alnahda/Desktop/Alnahda/Takafu/Data/Round 2-2020/2020_HR Survey/Verification of Policies.xlsx", sheet("stata") firstrow clear
keep ResponseId verified_*

* (2) merge with data
merge 1:1 ResponseId using "$temp_dta/linked.dta"
assert _merge!=1
drop _merge


***************
* Clean & label
***************

* (1) Correct Qualtrics startdate from Mountain Time (MT), UTC-07, to Arabian Standard Time (AST),UTC+03
gen double startdate_MT = clock(StartDate , "MDY hm")
gen double startdate_AST = startdate_MT + msofhours(10)
format startdate_MT %tc
format startdate_AST %tc
label variable startdate_MT "Survey starting date in Mountain Time (MT)"
label variable startdate_AST "Survey starting date in Arabia Standard Time (AST)"

gen double enddate_MT = clock(EndDate , "MDY hm")
gen double enddate_AST = enddate_MT + msofhours(10)
format enddate_MT %tc
format enddate_AST %tc
label variable enddate_MT "Survey ending date in Mountain Time (MT)"
label variable enddate_AST "Survey ending date in Arabia Standard Time (AST)"

* (2) Clean company info
rename Company company
label variable company "Company name"

label define yesno 1 "No" 2 "Yes" 
encode PartnerofAlnahda, gen(partner) label(yesno)
label variable partner "Yes if company is a partner of Alnahda"

encode ScorecardRequested, gen(scorecard) label(yesno)
label variable partner "Yes if company requested a scorecard"
rename ResponseId id
label variable id "Qualtrics response ID"

destring Progress, gen(progress)
label variable progress "Rate of completion of the survey"

destring Durationinseconds, gen(duration)
label variable duration "Duration of survey in seconds"

label define finished 0 "False" 1 "True" 
encode Finished, gen(finished) label(finished)
label variable finished "Yes if survey was completed"

encode Q1, gen(filling_method)
label variable filling_method "Q1 How are you filling this survey?"

egen rep_ = concat(Q2_1 Q2_2 Q2_3 Q2_4 Q2_5 Q2_6)
encode rep_, gen(rep) 
label variable rep "Q2 Name of the Alnahda representative during the session"
drop rep_

label define gender01 0 "Male" 1 "Female" 99 "I prefer not to answer this question"
encode Q3, gen(gender_hr) label(gender01)
replace gender_hr=1 if company=="Abdulla Fouad Group" // was female
replace gender_hr=0 if company=="Rawabi Holding" // was male
label variable gender_hr "Q3 Gender of employer representative (HR)"

* (3) TODO: Correcting companies industries
replace Q4="Telecommunication, Mail, and Information Technology (IT)" if Q4=="Telecommunication, Mail, Information Technology (IT), Storage and Transport"

replace Q4="Business Services" if Q4=="Business Services, Finance, Insurance, and Audit Services"
replace Q4="Business Services" if company=="Tasamy for Impact" 
replace Q4="Business Services" if company=="Beam Consultancy and Research Company" 
replace Q4="Business Services" if company=="The Palladium Group" 
replace Q4="Business Services" if company=="Hawaz" 
replace Q4="Business Services" if company=="KPMG" 
replace Q4="Business Services" if company=="Alturki Holding" 
replace Q4="Business Services" if company=="Latham Watkins" 
replace Q4="Business Services" if company=="Aeon strategy" 
replace Q4="Business Services" if company=="Olayan Group - Olayan Saudi Holding Company (OSHCO)" 

replace Q4="Finance & Insurance" if company=="Banque Saudi Fransi" 

replace Q4="Petroleum & Mining" if company=="Petroleum, Mining, and Gas" 


// a company didn't answer the industry question. Correct industry was obtained from enumerators sheet corrected using
replace Q4="Trade, Retail, and Sale and Maintenance of Motor Vehicles" if company == "Abdulla Fouad Group" 
// fill manually the industries of companies that didn't fill hr survey yet
replace Q4="Telecommunication, Mail, and Information Technology (IT)" if company == "STC Channels" 
replace Q4="Transport and Logistics" if company == "Al Wefaq National Transport Company" 
replace Q4="Transport and Logistics" if company == "Samara" 
replace Q4="Petroleum & Mining" if company == "Saudi Aramco Mobil Refinery Company" 

label define industry /// 
1 "Agriculture & Fishing" ///
2 "Petroleum & Mining" ///
3 "Manufacturing" ///
4 "Electricity, Gas & Water" ///
5 "Construction" ///
6 "Trade, Retail, and Sale and Maintenance of Motor Vehicles" ///
7 "Telecommunication, Mail, and Information Technology (IT)" ///
8 "Business Services" ///
9 "Social services (including NGOs)" ///
10 "Accommodation and Food Service activities and Tourism" ///
11 "Real Estate activities" ///
12 "Education" ///
13 "Health activities" ///
14 "Finance & Insurance" ///
15 "Transport and Logistics" ///
99 "I prefer not to answer this question"
encode Q4, gen(industry) label(industry)
label variable industry "Q4 Company industry as listed by HR"


// In Q7, HR reported their compnay size from a set of categories. Some included employees across the world, others included those in KSA only. That said, we don't use Q6 at all. Instead we generate our own categorical variable using Q8 which is the number of employees in KSA only.
label define comsize ///
1 "Micro (1-9 employees)" ///
2 "Small (10 – 49 employees)" ///
3 "Medium (50 – 499 employees)" ///
4 "Large (500 – 2999 employees)" ///
5 "Giant (3000+ employees)" ///
99 "I prefer not to answer this question" 
// encode Q7, gen(comsize_hr) label(comsize)
// label variable comsize_hr "Company size category, as reported by HR"

destring Q8, gen(num_emp)
label variable num_emp "Q9 Number of employees currently work in KSA"
gen comsize = .
replace comsize = 1 if num_emp<10
replace comsize = 2 if num_emp<50 & num_emp>=10
replace comsize = 3 if num_emp<500 & num_emp>=50
replace comsize = 4 if num_emp<3000 & num_emp>= 500
replace comsize = 5 if num_emp>=3000 & num_emp!=.
replace comsize = 99 if num_emp==.
label values comsize comsize
label variable comsize "Company size category, calculated using number of reported employees in Saudi Arabia"

replace Q6_3="Local-family/privately-owned business" if Q6_3=="Local family business/ Privately owned organization"

replace Q6_3 = "Local-family/privately-owned business" if company=="Alturki Holding - Masheed"
replace Q6_99 = "" if company=="Alturki Holding - Masheed"
replace Q6_99 = "" if company=="Olayan Group - Gulf Union Foods Company (GUC)"
renvars Q6_1-Q6_6 \ comtype_multi comtype_locint comtype_fam comtype_listed comtype_ngo comtype_endow 

label define segregation ///
1 "Segregated" ///
2 "Semi-segregated (i.e. separate offices with shared meeting rooms)" ///
3 "Mixed" ///
99 "I prefer not to answer this question"
encode Q10, gen(segregation) label(segregation)
label variable segregation "Q10 In terms of segregation of female and male employees, what type of work environment does this company have?"

label define gender_composition ///
1 "All male employees" ///
2 "All female employees" ///
3 "Majority of employees are men" ///
4 "Majority of employees are women" ///
5 "Mix of male and female employees " ///
99 "I prefer not to answer this question"
encode Q11, gen(gender_composition) label(gender_composition)
label variable gender_composition "Q11 What is the gender composition of employees in your organization?"

* (4) Drop invalid responses
sort startdate_AST

// gen de-identifier, companyid
// egen companyid = group(company)
// order companyid

gen comment = "" 
replace comment = "Before start of Takafu" if startdate_AST < tc(20jan2021 12:00:00)
replace comment = "Low progress \ Completed in less than 8 min" if (progress <= 32 | duration <= 466) & comment=="" 
replace comment = "Repeated partially filled surveys" if strpos(company, "incomplete")

replace comment = "This company was dropped based on team decision as they only have 1 completed employee response and no HR response" if company=="Saudi Aramco Mobil Refinery Company"
replace comment = "This company dropped" if company=="SAAB"


export excel id company startdate_AST enddate_AST progress duration gender_hr industry surveyname comment using "$summary_file", sheet("hr (all)") sheetreplace firstrow(variables)

drop if company == "Test" // drop 50 test responses
keep if Consent == "Yes" | Consent == "" // drop 0 nonconsenting HR, and keep those who haven't filled the survey yet
drop if strpos(company, "incomplete") // drop 3 repeated partially-filled surveys
drop if company=="Saudi Aramco Mobil Refinery Company"
drop if company=="SABB"

save "$hr_dta/hr_data.dta", replace
export excel using "$hr_dta/hr_data.xlsx", sheet("hr (after drop)") sheetreplace firstrow(varlabels)

export excel id company startdate_AST enddate_AST progress duration gender_hr industry surveyname comment using "$summary_file", sheet("hr (after drop)") sheetreplace firstrow(varlabels)

// TODO: remove temp directory


********************************************************************************
* SECTION 2: CLEAN EMPLOYEE SURVEY DATA
********************************************************************************

global temp_dta = "$path/2020_Employee Survey/Temporary data" // this folder is removed after cleaning the data 
capture mkdir "$temp_dta" // to create the directory in your workspace

**************************
* Merge all qualtrics data 
**************************

* (1) read all xlsx files extracted from qualtrics
cd "$emp_raw"
local filelist: dir "." files "*.xlsx", respectcase
di `filelist'
local num=0

* (2) convert .xlsx to .dta
foreach file of local filelist {
	import excel "`file'", allstring firstrow clear
	drop in 1
	tempfile file`++num'
	save "$temp_dta/`num'.dta", replace
}

* (3) appeand all dta files
use "$temp_dta/1.dta", clear
forvalues i = 2/`num' {
	append using "$temp_dta/`i'.dta" 
}

rename Company surveyname
label var surveyname "Qualtrics survey name"

save "$temp_dta/qualtrics_surveys.dta", replace
export excel using "$emp_dta/qualtrics_surveys.xlsx", firstrow(variables) replace


********************************************
* Merge company names with qualtrics surveys
********************************************

* (1) import manually linked company names with qualtrics id
import excel "$emp/emp_id.xlsx", sheet("Sheet1") firstrow clear
keep ResponseId	Company // keep esential variables // we need to figure out which responses are valid?

* (2) merge with qualtrics responses
merge 1:1 ResponseId using "$temp_dta/qualtrics_surveys.dta"
assert _merge==3
drop _merge


***************
* Clean & label
***************

* (1) correct Qualtrics startdate from Mountain Time (MT) to Arabian Standard Time (AST)
gen double startdate_MT = clock(StartDate , "MDY hm")
gen double startdate_AST = startdate_MT + msofhours(10)
format startdate_MT %tc
format startdate_AST %tc
label variable startdate_MT "Survey starting date in Mountain Time (MT)"
label variable startdate_AST "Survey starting date in Arabia Standard Time (AST)"

gen double enddate_MT = clock(EndDate , "MDY hm")
gen double enddate_AST = enddate_MT + msofhours(10)
format enddate_MT %tc
format enddate_AST %tc
label variable enddate_MT "Survey ending date in Mountain Time (MT)"
label variable enddate_AST "Survey ending date in Arabia Standard Time (AST)"

* (2) clean basic company info
rename ResponseId id
label variable id "Qualtrics response ID"

rename Company company
label variable company "Company name"

destring Progress, gen(progress)
label variable progress "Rate of completion of the survey"

destring Durationinseconds, gen(duration)
label variable duration "Duration of survey in seconds"

label define finished 0 "False" 1 "True" 
encode Finished, gen(finished) label(finished)
label variable finished "Yes if survey was completed"

encode Q1, gen(filling_method)
label variable filling_method "Q1 How are you filling this survey?"

egen rep_ = concat(Q2_1 Q2_2 Q2_3 Q2_4 Q2_5 Q2_6)
encode rep_, gen(rep) 
label variable rep "Q2 Name of the Alnahda representative during the session"
drop rep_


* (3) correcting employees industries using hr data
label define industry_emp /// 
1 "Agriculture & Fishing" ///
2 "Petroleum, Mining, and Gas" ///
3 "Manufacturing" ///
4 "Electricity, Gas & Water" ///
5 "Construction" ///
6 "Trade, Retail, and Sale and Maintenance of Motor Vehicles" ///
7 "Telecommunication, Mail, Information Technology (IT), Storage and Transport" ///
8 "Business Services, Finance, Insurance, and Audit Services" ///
9 "Social services (including NGOs)" ///
10 "Accommodation and Food Service activities and Tourism" ///
11 "Real Estate activities" ///
12 "Education" ///
13 "Health activities" ///
14 "Corporate ownership and management" ///
99 "I prefer not to answer this question"
encode Q3, gen(industry_emp) label(industry_emp)
label variable industry_emp "Q3 Industry, as reported by employee"


*****************
* Clean questions
*****************
label define yesNo99 ///
1 "Yes" ///
0 "No" ///
99 "I prefer not to answer this question", replace


* clean Q4
label define gender ///
0 "Male" ///
1 "Female" ///
99 "I prefer not to answer this question", replace
encode Q4, gen(gender) label(gender)
label variable gender "Q4 What is your gender?"

* clean Q5
label define nationality ///
1 "Saudi" ///
2 "Non-Saudi" ///
99 "I prefer not to answer this question"
encode Q5, gen(nationality) label(nationality)

* clean Q6
label define marital ///
1 "Single (never married) " ///
2 "Married " ///
3 "Widowed " ///
4 "Divorced " ///
5 "Separated " ///
99 "I prefer not to answer this question "
encode Q6, gen(marital) label(marital)

* clean Q7
replace Q7_2_TEXT="1" if strpos(Q7_2_TEXT,"One")
replace Q7_2_TEXT="2" if strpos(Q7_2_TEXT,"اثنان")
replace Q7_2_TEXT="3" if strpos(Q7_2_TEXT,"ثلاث")
replace Q7_2_TEXT="3" if strpos(Q7_2_TEXT,"ثلاثة")
replace Q7_2_TEXT="5" if strpos(Q7_2_TEXT,"five")
replace Q7_2_TEXT="3" if strpos(Q7_2_TEXT,"3")
replace Q7_2_TEXT="." if strpos(Q7_2_TEXT,"chaza")

replace Q7_2_TEXT="." if Q7_2_TEXT=="I "
replace Q7_2_TEXT="1" if strpos(Q7_2_TEXT,"١")
replace Q7_2_TEXT="2" if strpos(Q7_2_TEXT,"٢")
replace Q7_2_TEXT="3" if strpos(Q7_2_TEXT,"٣")
replace Q7_2_TEXT="4" if strpos(Q7_2_TEXT,"٤")

destring Q7_2_TEXT, gen(numchildrenbelow18)
replace numchildrenbelow18 = 0 if Q7_1=="I do not have any children"

* clean Q8
encode Q8, gen(guardianNonChild) label(yesNo99)

* clean Q9
encode Q9, gen(elderly) label(yesNo99)

* clean Q10
replace Q10="Illiterate" if Q10=="Illiterate "
replace Q10="Primary" if Q10=="Primary "
replace Q10="Technical/vocational training (vocational training focuses on specific careers like tourism and hospitality and focuses on the practical application of skills learned)" if Q10=="Technical/vocational training (vocational training focuses on specific careers like tourism and hospitality and focuses on the practical application of skills learned) "
replace Q10="Bachelor's degree" if Q10=="Bachelor's degree "
replace Q10="Master's degree" if Q10=="Master's degree "
replace Q10="Doctorate degree" if Q10=="Doctorate degree "
replace Q10="Other (Please specify):" if Q10=="Other (Please specify): "
replace Q10="I prefer not to answer this question" if Q10=="I prefer not to answer this question "
// correct Q10 values based on Q10_98_TEXT answers if possible
replace Q10="Bachelor's degree" if Q10_98_TEXT=="]بكالوريوس لغة إنجليزية+دبلوم عالي موارد بشرية"
replace Q10="Bachelor's degree" if Q10_98_TEXT=="Bachelors and then certificates in accounting"
replace Q10="Bachelor's degree" if Q10_98_TEXT=="بكالوريوس عن بعد"
replace Q10="Bachelor's degree" if Q10_98_TEXT=="Bachelor's degree + CFA"
replace Q10="Master's degree" if Q10_98_TEXT==" Master's degree "
replace Q10="Master's degree" if Q10_98_TEXT=="ولدي شهادة ماجستير وشهادات أخرى عن طريق التعلم عن بعد"
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم عالي"
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم"
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم ادخال بيانات"
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم معهد"
replace Q10="College diploma" if Q10_98_TEXT=="ديلون ادر مصرفيه" // دبلوم اداره مصرفيه
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم سنة مكثفة بعد الثانوي في مجال السفر والسياحة"
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم موارد بشرية + دبلوم لغة انجليزية"
// not sure about the following degrees 
replace Q10="Master's degree" if Q10_98_TEXT=="MMBA"  // is this MBA?
replace Q10="Bachelor's degree" if Q10_98_TEXT=="دبلوم عالي سنة بعد البكالوريوس" 
replace Q10="Technical/vocational training (vocational training focuses on specific careers like tourism and hospitality and focuses on the practical application of skills learned)" if Q10_98_TEXT=="ITI IN COMPUTER (COPA 1 YEAR DEGREE)" // COPA ITI is one of the best trade of ITI course. COPA full form or meaning is Computer operator and programming assistant. This computer-related ITI trade is of 1 year, during which students are given knowledge of basic computer internet and programming. 
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم صيانه شبكات -حاسب ألي"
replace Q10="College diploma" if Q10_98_TEXT=="EXECUTIVE DIPLOMA"
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم فندقيه" 
replace Q10="College diploma" if Q10_98_TEXT=="دبلوم فندقيه" 
replace Q10="College diploma" if Q10_98_TEXT=="Simple FA"  // in Pakistan, Simple FA stands for Faculty of Arts. It is a two-year intermediate level higher secondary school certificate (HSSC) which is being offered by colleges. source: https://talib.pk/coursedetail/45-f-a-arts
replace Q10="Secondary (High school certificate)" if Q10_98_TEXT=="ثاني ثانوي علمي"  // is this correct given they don't have highschool certificate?
replace Q10="Secondary (High school certificate)" if Q10_98_TEXT=="طالب جامعي انتساب" // still persuing a Bachelor degree
replace Q10="Secondary (High school certificate)" if Q10_98_TEXT=="اخر سنة بكالريوس" // still persuing a Bachelor degree
replace Q10="Other (Please specify):" if Q10_98_TEXT=="Professional Certification" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="Professional Degree" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="تمديد انابيب" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="Graduated" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="General cookery" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="دورات حاسب الي .. ودوه لغه انحليزيه" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="Degree and Professional Qualification (Chartered Accountant)" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="Certified Accountant" 
replace Q10="Other (Please specify):" if Q10_98_TEXT=="CPA" // Certified Public Accountant
replace Q10="Other (Please specify):" if Q10_98_TEXT=="Multiple other certifications"
replace Q10="Other (Please specify):" if Q10_98_TEXT=="certificate of ticketing and reservation" 
label define edudegree ///
1 "Illiterate" ///
2 "Primary" ///
3 "Secondary (High school certificate)" ///
4 "College diploma" ///
5 "Technical/vocational training (vocational training focuses on specific careers like tourism and hospitality and focuses on the practical application of skills learned)" ///
6 "Bachelor's degree" ///
7 "Master's degree" ///
8 "Doctorate degree" ///
98 "Other (Please specify):" ///
99 "I prefer not to answer this question"
encode Q10, gen(edudegree) label(edudegree)
label variable edudegree "Q10 What is the highest degree or level of schooling you have completed?"
replace edudegree=3 if Q12_98_TEXT=="high school "

* clean Q12
replace Q12="I did not receive a degree" if Q12=="I did not receive a degree "
replace Q12="Accounting and Finance" if Q12=="Accounting and Finance "
replace Q12="Science (Biology, Chemistry, Physics...etc.)" if Q12=="Science (Biology, Chemistry, Physics...etc.)  "
replace Q12="Law" if Q12=="Law "
replace Q12="Communication and Media" if Q12=="Communication and Media "
replace Q12="Computing and Technology" if Q12=="Computing and Technology "
replace Q12="Public Policy and Business Management" if Q12=="Public Policy and Business Management "
replace Q12="Tourism and Hospitality" if Q12=="Tourism and Hospitality " 
replace Q12="Building Technician and Construction" if Q12=="Building Technician and Construction "
// correcting Q12 values based on Q12_98_TEXT answers if possible
replace Q12="Accounting and Finance" if strpos(Q12_98_TEXT,"Wealth Managment")
replace Q12="Accounting and Finance" if strpos(Q12_98_TEXT,"إدارة أعمال - تمويل دولي")
replace Q12="Accounting and Finance" if strpos(Q12_98_TEXT,"ادره مصرفيه")
replace Q12="Accounting and Finance" if strpos(Q12_98_TEXT,"التجارة الالكترونية")
replace Q12="Accounting and Finance" if strpos(Q12_98_TEXT,"المبيعات و التسويق")
replace Q12="Arts & Humanities (includes languages, literature, history, geography, religion)" if strpos(Q12_98_TEXT,"Bachelor Social Services")
replace Q12="Arts & Humanities (includes languages, literature, history, geography, religion)" if strpos(Q12_98_TEXT,"English Language")
replace Q12="Arts & Humanities (includes languages, literature, history, geography, religion)" if strpos(Q12_98_TEXT,"English Translation")
replace Q12="Arts & Humanities (includes languages, literature, history, geography, religion)" if strpos(Q12_98_TEXT,"اصول الدين")
replace Q12="Arts & Humanities (includes languages, literature, history, geography, religion)" if strpos(Q12_98_TEXT,"خدمة اجتماعية")
replace Q12="Arts & Humanities (includes languages, literature, history, geography, religion)" if strpos(Q12_98_TEXT,"علم نفس")
replace Q12="Communication and Media" if strpos(Q12_98_TEXT,"BBA in Marketing")
replace Q12="Communication and Media" if strpos(Q12_98_TEXT,"Marketing and Sales")
replace Q12="Communication and Media" if Q12_98_TEXT=="Marketing"
replace Q12="Communication and Media" if Q12_98_TEXT=="Marketing "
replace Q12="Communication and Media" if strpos(Q12_98_TEXT,"الإعلام")
replace Q12="Communication and Media" if Q12_98_TEXT == "التسويق"
replace Q12="Communication and Media" if strpos(Q12_98_TEXT,"التصاميم والفنون")
replace Q12="Computing and Technology" if strpos(Q12_98_TEXT,"computer science")
replace Q12="Computing and Technology" if strpos(Q12_98_TEXT,"Food Technology")
replace Q12="Computing and Technology" if strpos(Q12_98_TEXT,"Management Information Systems")
replace Q12="Computing and Technology" if strpos(Q12_98_TEXT,"Management of Information Systems")
replace Q12="Computing and Technology" if strpos(Q12_98_TEXT,"نظم معلومات اداريه")
replace Q12="Economics and Statistics" if strpos(Q12_98_TEXT,"الاقتصاد")
replace Q12="Engineering and Architecture" if strpos(Q12_98_TEXT,"MECHANICAL ENGINEERING")
replace Q12="Engineering and Architecture" if strpos(Q12_98_TEXT,"الهندسة المعلوماتية")
replace Q12="Engineering and Architecture" if strpos(Q12_98_TEXT,"هندسة زراعية")
replace Q12="I did not receive a degree" if strpos(Q12_98_TEXT,"high school")
replace Q12="I did not receive a degree" if strpos(Q12_98_TEXT,"I did 10+2 with commerce and computer subject")
replace Q12="I did not receive a degree" if strpos(Q12_98_TEXT,"Sales and Marketing")
replace Q12="I did not receive a degree" if strpos(Q12_98_TEXT,"ثانوي علوم طبيعية")
replace Q12="I did not receive a degree" if strpos(Q12_98_TEXT,"مجال الامن والسفر والسياحه")
replace Q12="Medicine and Health" if strpos(Q12_98_TEXT,"العلوم الصيدلانية")
replace Q12="Medicine and Health" if strpos(Q12_98_TEXT,"الصحة والسلامة")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Bachelor of Business Administration")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Business Administration and Entrepreneurship")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Business administration General")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"BUSINESS ADMINISTRATION")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Business Management and Marketing")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Business Management degree")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Business Marketing and Administration")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Business")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"HR & Education")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"HR Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"HR")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Human Recourses Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Human Recourses")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Human Resource")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Human Resources Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"management sciences")
replace Q12="Public Policy and Business Management" if Q12_98_TEXT=="Management"
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"MASTER IN BUSINESS ADMINISTRATION")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Masters in Business Administraion (MBA in supply chain)")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"MBA")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Operations & Project Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Project Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Risk Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Science of Human Resource Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Strategy and business policy")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Supply chain management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Supply Chain Management")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"Supply Chain")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"إدارة المكاتب")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"ادارة اعمال")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"ادارة الاعمال والقانون")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"ادارة الاعمال وشؤون الموظفين")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"ادارة الاعمال")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"ادارة الموارد البشرية")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"ادارة عامة")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"ادراة الاعمال")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"الإقتصاد وإدارة الأعمال")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"الادارة")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"السكرتير التنفيذي")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"السلامة المهنية وبيئة العمل السليمة")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"العلوم الإدارية")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"العلوم الادارية")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"الموارد البشرية")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"دبلوم موارد البشرية من الغرفة التجارية")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"دبلوم موارد بشرية")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"سكرتير تنفيذي")
replace Q12="Public Policy and Business Management" if strpos(Q12_98_TEXT,"علوم ادارية")
replace Q12="Science (Biology, Chemistry, Physics...etc.)" if strpos(Q12_98_TEXT,"General Science")
replace Q12="Science (Biology, Chemistry, Physics...etc.)" if strpos(Q12_98_TEXT,"في الكيمياء")
replace Q12="Tourism and Hospitality" if strpos(Q12_98_TEXT,"ادارة سياحية وفندقية")
label define educationmajor ///
1 "I did not receive a degree" ///
2 "Accounting and Finance" ///
3 "Education" ///
4 "Engineering and Architecture" ///
5 "Medicine and Health" ///
6 "Science (Biology, Chemistry, Physics...etc.)" ///
7 "Law" ///
8 "Arts & Humanities (includes languages, literature, history, geography, religion)" ///
9 "Communication and Media" ///
10 "Computing and Technology" ///
11 "Economics and Statistics" ///
12 "Public Policy and Business Management" ///
13 "Tourism and Hospitality" ///
14 "Building Technician and Construction" ///
98 "Other (Please specify):" ///
99 "I prefer not to answer this question"
encode Q12, gen(educationmajor) label(educationmajor)
label variable educationmajor "Q12 In what field have you received your highest degree, diploma or certificate?" 

* Clean Q14
replace Q14="1-2 years" if Q14=="1-2 years "
replace Q14="3-5 years" if Q14=="3-5 years "
replace Q14="6-9 years" if Q14=="6-9 years "
replace Q14="10-15 years" if Q14=="10-15 years "
replace Q14="16-20 years" if Q14=="16-20 years "
replace Q14="More than 20 years" if Q14=="More than 20 years "
replace Q14="I prefer not to answer this question" if Q14=="I prefer not to answer this question "
label define experiance ///
1 "Less than a year" ///
2 "1-2 years" ///
3 "3-5 years" ///
4 "6-9 years" ///
5 "10-15 years" ///
6 "16-20 years" ///
7 "More than 20 years" ///
99 "I prefer not to answer this question"
encode Q14, gen(exptotal) label(experiance)
label variable exptotal "Q14 How many total years of work experience (including your current and previous employment) do you have?"


* Clean Q15
replace Q15="Makkah" if strpos(Q15_98_TEXT,"جدة")
replace Q15="Makkah" if strpos(Q15_98_TEXT,"Jeddah")
replace Q15="Makkah" if strpos(Q15_98_TEXT,"JEDDAH")
replace Q15="Makkah" if strpos(Q15_98_TEXT,"jeddah")
replace Q15="Makkah" if strpos(Q15_98_TEXT,"رابغ")
replace Q15="Eastern Province" if strpos(Q15_98_TEXT,"hafer albatin")
replace Q15="Eastern Province" if strpos(Q15_98_TEXT,"الجبيل")
replace Q15="Eastern Province" if strpos(Q15_98_TEXT,"Jubail")
replace Q15="Eastern Province" if strpos(Q15_98_TEXT,"Dammam")
replace Q15="Eastern Province" if strpos(Q15_98_TEXT,"الخبر")
replace Q15="Eastern Province" if strpos(Q15_98_TEXT,"khobar")
replace Q15="Eastern Province" if strpos(Q15_98_TEXT,"Khobar")
replace Q15="Medinah" if strpos(Q15_98_TEXT,"ينبع")
replace Q15="Riyadh" if strpos(Q15_98_TEXT,"سدير")
replace Q15="Asir" if strpos(Q15_98_TEXT,"مدينة بيشة")
replace Q15="Not in Saudi Arabia" if strpos(Q15_98_TEXT,"Jordan")
replace Q15="Not in Saudi Arabia" if strpos(Q15_98_TEXT,"Beirut")
replace Q15="Not in Saudi Arabia" if strpos(Q15_98_TEXT,"Lebanon")
replace Q15="Not in Saudi Arabia" if strpos(Q15_98_TEXT,"Dubai")

replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"جدة")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Jeddah")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"JEDDAH")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"jeddah")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"رابغ")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"hafer albatin")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"الجبيل")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Jubail")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Dammam")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"الخبر")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"khobar")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Khobar")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"ينبع")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"سدير")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"مدينة بيشة")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Jordan")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Beirut")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Lebanon")
replace Q15_98_TEXT="" if strpos(Q15_98_TEXT,"Dubai")

label define region ///
1 "Riyadh" ///
2 "Makkah" ///
3 "Medinah" ///
4 "Qassim" ///
5 "Eastern Province" ///
6 "Asir" ///
7 "Tabuk" ///
8 "Hail" ///
9 "Northern Borders" ///
10 "Jazan" ///
11 "Najran" ///
12 "Al Baha" ///
13 "Al Jouf" ///
98 "Other (Please specify):" ///
99 "I prefer not to answer this question"  
encode Q15, gen(region) label(region)


* clean Q16
replace Q16="Less than a year" if Q16=="Less than a year "
replace Q16="1-2 years" if Q16=="1-2 years "
replace Q16="3-5 years" if Q16=="3-5 years "
replace Q16="6-9 years" if Q16=="6-9 years "
replace Q16="16-20 years" if Q16=="16-20 years "
replace Q16="More than 20 years" if Q16=="More than 20 years "
replace Q16="I prefer not to answer this question" if Q16=="I prefer not to answer this question "
encode Q16, gen(expcurrent) label(experiance)
label variable expcurrent "Q16 How long have you been employed in this organization?"

* Clean Q20
replace Q20="Non-management employee" if Q20=="Non-management employee (i.e. Clerical workers, sales & service employees, technicians, security guards)"
replace Q20="First-Level manager" if Q20=="First-Level manager (i.e Team leader, Foreman, or Supervisor) [Top function is to personally oversee and direct operative employees]"
replace Q20="Middle manager" if Q20=="Middle manager (i.e General managers, Branch managers, or Departmental Managers) [Top function is providing organizational and directional functions] "
replace Q20="Senior manager" if Q20=="Senior manager (i.e Board of directors, Chief executive, or Managing Director) [Top function is to manage goals and policies for an enterprise]"

replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "منسق")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مساعد")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "خصائي")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "محاسب")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "موظف عادي")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "محلل")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "محاضر")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مهندس")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "باحث قانوني")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "IT")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Web Developer")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Engineer")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "engineer")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Team Member ")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "sales")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Waiter")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "DIRECT WORK")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Entry level")
replace Q20="Non-management employee" if strpos(lower(Q20_98_TEXT), "assist")
replace Q20="Non-management employee" if strpos(lower(Q20_98_TEXT), "coord")
replace Q20="Non-management employee" if strpos(lower(Q20_98_TEXT), "special") 
replace Q20="Non-management employee" if strpos(lower(Q20_98_TEXT), "junior") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Data Scientist") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "عالم بيانات") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Trainee (Tamheer program)") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "اعمل مشغلة انتاج") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "desktop support") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "accountant") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "خبير فني") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مسؤل حماية من الإشعاع Radiation Safety Officer") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مبيعات") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "منفذ مبيعات") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "G.E.E/Tec. Suppoert") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "ممثل قانوني") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "متوسط المستوى") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "TRAVEL ADVISOR") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مخلص جمرك") 
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Analyst")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Finance officer")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "صراف")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "خبير في مجال عملي")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Middle Office Officer")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "خبير")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "PMO")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "PMO")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "PMO")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Senior Officer")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "موظف في الادارة العليا")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مسؤول")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مراجع رئيسي")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Senior SAP Consultant")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مسئول")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "استشاري تأجير")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مستشار كبير زكاة وضرائب")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "back office support & fransi phone admin")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مستشار كبير زكاة وضرائب")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "llegal Advisor")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "senior facilitator")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "مراجع داخلي ")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "امين صندوق")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "موارد بشرية")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "STAFF")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Key account officer")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "senior facilitator")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Consultant")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "Accounts Clerck")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "agent")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "senior analyst")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "خدمات عامة")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "senior analyst")
replace Q20="Non-management employee" if strpos(Q20_98_TEXT, "AR Accountant")

replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مدرب")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مدير علاقة")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مدير محفظة")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مدير محفظة")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مدير حساب")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "Assitant Relationship manager")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "اداري")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مراقب مالي")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "supervisory level")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "supervisor")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مسؤول خدمات الموظفين")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "Middle")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مديرة القسم النسائي")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مدير امن")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "Relationship Manager")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مديرة القسم النسائي")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مدير")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مديرة كونتر")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "Administrator")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مشرف")
replace Q20="First-Level manager" if strpos(Q20_98_TEXT, "مديرة كونتر")
replace Q20="Middle manager" if strpos(Q20_98_TEXT, "Operation integrity champion")

replace Q20_98_TEXT="" if Q20!="Other (Please specify):"

// TODO: reclassify those below with the help of team
// replace Q20 = "First-Level manager" if strpos(Q20_98_TEXT, "مدير") | strpos(Q20_98_TEXT, "اداري") | strpos(Q20_98_TEXT, "مشرف") | strpos(Q20_98_TEXT, "مسؤول") |  strpos(lower(Q20_98_TEXT), "admin") | strpos(lower(Q20_98_TEXT), "coord") | strpos(lower(Q20_98_TEXT), "senior") | strpos(lower(Q20_98_TEXT), "champion")
// replace pos = "Senior manager" if strpos(Q20_98_TEXT, "استشاري") | strpos(Q20_98_TEXT, "مستشار") |   strpos(lower(Q20_98_TEXT), "admin") | strpos(lower(Q20_98_TEXT), "Consult") 

label define position ///
1 "Non-management employee" ///
2 "First-Level manager" ///
3 "Middle manager" ///
4 "Senior manager" ///
98 "Other (Please specify):" ///
99 "I prefer not to answer this question"
encode Q20, gen(position) label(position)

* clean Q24
label define perception_rep ///
1 "Men are under-represented in this organization " ///
2 "Men and women are equally represented in this organization " ///
3 "Women are under-represented in this organization " ///
97 "I do not know " ///
99 "I prefer not to answer this question "
encode Q24, gen(perception_rep) label(perception_rep)
label variable perception_rep "Q24 How, in your opinion, are women and men represented in this organization?"

* clean Q25
replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"طبيعة العمل ") 
replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"طبيعة الوظائف") 
replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"they can't work in remote field") 

replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"ظروف العمل الميداني") 
replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"مجال الخرسانه الجاهزه غير ملائم للنساء") 
replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"المهنة ملائمة أكثر للرجال") 
replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"المهنة اتوقع ثقيلة على النساء") 
replace Q25_1="Occupation more suited or appealing for men" if strpos(Q25_98_TEXT,"ظروف العمل لا تصلح للنساء") 
replace Q25_5="Lack of mobility (i.e. commute to work, traveling for work)" if strpos(Q25_98_TEXT,"Field mobility limitations") 
replace Q25_7="Women have less work experience" if strpos(Q25_98_TEXT,"Qualifications") 

replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"طبيعة العمل")
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"طبيعة الوظائف") 
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"they can't work in remote field") 
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"ظروف العمل الميداني") 
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"مجال الخرسانه الجاهزه غير ملائم للنساء")
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"المهنة ملائمة أكثر للرجال")
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"المهنة اتوقع ثقيلة على النساء")
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"ظروف العمل لا تصلح للنساء")
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"Field mobility limitations")
replace Q25_98_TEXT="" if strpos(Q25_98_TEXT,"Qualifications")

replace Q25_98="" if Q25_98_TEXT==""

* clean Q27
label define yesnodontknow99 ///
0 "No" ///
1 "Yes" ///
97 "I do not know" ///
99 "I prefer not to answer this question" 
encode Q27, gen(changeindustry) label(yesnodontknow99)
label variable changeindustry "Q27 Do you have a preference for a certain industry?"

* clean Q28
label define perferedindustry /// 
1 "Agriculture & Fishing" ///
2 "Petroleum & Mining, & Gas" ///
3 "Manufacturing" ///
4 "Electricity, Gas & Water" ///
5 "Construction" ///
6 "Trade, Retail and Sale and Maintenance of Motor Vehicles" ///
7 "Telecommunication, Mail, Information Technology (IT), Storage, and Transport" ///
8 "Business Services, Finance, Insurance, and Audit Services" ///
9 "Social services (including NGOs)" ///
10 "Accommodation & Food Service activities and Tourism" ///
11 "Real Estate activities" ///
12 "Education" ///
13 "Health activities" ///
98 "Other (Please specify):" ///
99 "I prefer not to answer this question" 
encode(Q28), gen(perferedindustry) label(perferedindustry)
label variable perferedindustry "Q28 Which industry would you prefer to work in?"
replace perferedindustry=6 if strpos(Q28_98_TEXT,"التجار")
replace perferedindustry=6 if Q28_98_TEXT=="Manufacturing & Distriburtion"
replace perferedindustry=6 if strpos(Q28_98_TEXT,"Retail")
replace perferedindustry=6 if strpos(Q28_98_TEXT,"مجال اللتسويق والمبيعات وخدمة العملاء أو الموارد البشرية")
replace perferedindustry=6 if strpos(Q28_98_TEXT,"marketing")
replace perferedindustry=6 if strpos(Q28_98_TEXT,"Car Rental and leasing")
replace perferedindustry=6 if strpos(Q28_98_TEXT,"Vehicles Leasing & Rental industry")
replace perferedindustry=7 if strpos(Q28_98_TEXT,"Supply Chain field in general")
replace perferedindustry=7 if strpos(Q28_98_TEXT,"e-commerce")
replace perferedindustry=8 if strpos(Q28_98_TEXT,"البنوك")
replace perferedindustry=8 if Q28_98_TEXT=="Audit"
replace perferedindustry=8 if strpos(Q28_98_TEXT,"Investment Management")
replace perferedindustry=10 if strpos(Q28_98_TEXT,"سفر و سياحة")
replace perferedindustry=10 if strpos(Q28_98_TEXT,"الترفيه")
replace perferedindustry=10 if strpos(Q28_98_TEXT,"Events")
replace perferedindustry=10 if strpos(Q28_98_TEXT,"Hospitality")
replace perferedindustry=10 if strpos(Q28_98_TEXT,"Aviation")
replace perferedindustry=10 if strpos(Q28_98_TEXT,"Entertainment")
replace perferedindustry=13 if strpos(Q28_98_TEXT,"Medical Field")
replace Q28_98_TEXT="" if perferedindustry!=98
// we correct the response on Q27 to No if an employee choose their same industry
gen match = perferedindustry==industry_emp if perferedindustry!=.
replace changeindustry=0 if match==1 
drop match
replace perferedindustry=. if changeindustry!=1


* clean Q29
replace Q29_1="" if changeindustry!=1
replace Q29_2="" if changeindustry!=1
replace Q29_3="" if changeindustry!=1
replace Q29_4="" if changeindustry!=1
replace Q29_5="" if changeindustry!=1
replace Q29_6="" if changeindustry!=1
replace Q29_7="" if changeindustry!=1
replace Q29_8="" if changeindustry!=1
replace Q29_9="" if changeindustry!=1
replace Q29_98="" if changeindustry!=1
replace Q29_99="" if changeindustry!=1
replace Q29_98_TEXT="" if changeindustry!=1

* clean Q30
encode Q30, gen(trychangeindustry) label(yesnodontknow99)
label variable trychangeindustry "Have you applied for a job in your preferred industry before your current job?"

* clean Q31
encode Q31, gen(overemployment) label(yesnodontknow99)
label variable overemployment "Q31 If you had the opportunity to work one less day each week and receive 20% less pay would you take that opportunity?"

* clean Q32
encode Q32, gen(underemployment) label(yesnodontknow99)
label variable underemployment "Q32 If you had the opportunity to work one more day each week and receive 20% more pay would you take that opportunity?"


* clean Q33
replace Q33="Less than 3,000" if Q33=="Less than 3,000 "
replace Q33="5,000-6,999" if Q33=="5,000-6,999 "
replace Q33="7,000-8,999" if Q33=="7,000-8,999 "
replace Q33="9,000-10,999" if Q33=="9,000-10,999 "
replace Q33="11,000-12,999" if Q33=="11,000- 12,999 "
replace Q33="13,000-14,999" if Q33=="13,000-14,999 "
replace Q33="15,000-16,999" if Q33=="15,000-16,999 "
replace Q33="19,000-20,999" if Q33=="19,000-20,999 "
replace Q33="21,000-24,999" if Q33=="21,000-24,999 "
replace Q33="25,000-29,999" if Q33=="25,000-29,999 "
replace Q33="30,000-39,999" if Q33=="30,000-39,999 "
replace Q33="40,000-45,000" if Q33=="40,000-45,000 "
replace Q33="I do not know" if Q33=="I do not know "
replace Q33="I prefer not to answer this question" if Q33=="I prefer not to answer this question "
label define salarynobenefit ///
1 "Less than 3,000" ///
2 "3,000-4,999" ///
3 "5,000-6,999" ///
4 "7,000-8,999" ///
5 "9,000-10,999" ///
6 "11,000-12,999" ///
7 "13,000-14,999" ///
8 "15,000-16,999" ///
9 "17,000-18,999" ///
10 "19,000-20,999" ///
11 "21,000-24,999" ///
12 "25,000-29,999" ///
13 "30,000-39,999" ///
14 "40,000-45,000" ///
15 "More than 45,000" ///
97 "I do not know" ///
99 "I prefer not to answer this question"
encode Q33, gen(salarynobenefit) label(salarynobenefit)
label variable salarynobenefit "Q33 What is your monthly salary (including, housing and transportation financial subsidies) in Saudi Riyals in your current employment?"

* clean Q34
destring Q34, gen(benefits)
tabstat benefits, s(mean) by(company)
tabstat benefits if company=="Olayan Group - Olayan Food Services (OFS)" | company=="Endeavor" | company=="Alturki Holding" , s(mean median n) by(company)



* clean Q36
label define neg ///
0 "No" ///
1 "Yes" ///
2 "Not applicable, this is my first job" ///
99 "I prefer not to answer this question" 
encode Q36, gen(negbefore) label(neg)
label variable negbefore "Q36 Have you negotiated your salary at any point in your previous employment?"

* clean Q37
encode Q37, gen(negcurrent) label(neg)
label variable negcurrent "Q37 During your recruitment into your current position, did you negotiate for a higher salary after receiving the job offer?"

* clean Q38
encode Q38, gen(negresult) label(neg)
label variable negresult "Q38 Was the negotiation successful in increasing the salary offer?"

* clean Q39
label define negwhynot ///
1 "I was content with the offered position and with the offer" ///
2 "I did not know if the salary offer was negotiable" ///
3 "I did not have a benchmark for how much more money to negotiate for to match my professional value" ///
4 "I was afraid I might lose the offer if I negotiated" ///
5 "I do not have the skills to negotiate successfully" ///
6 "I did not want to seem egotistic, or aggressive or be disliked" ///
7 "Women are generally more accommodating in the workplace" /// 
98 "Other (Please specify):" ///
99 "I prefer not to answer this question" 
encode Q39, gen(negwhynot) label(negwhynot)
label variable negwhynot "Q38 Why did you not negotiate the salary offer? Please select the top three reasons"
// TODO: correct Q39 values based on Q39_98_TEXT answers if possible
replace negwhynot=1 if strpos(Q39_98_TEXT,"كان العرض المالي مقبولاً")
replace negwhynot=1 if strpos(Q39_98_TEXT,"No need for now")
replace negwhynot=1 if strpos(Q39_98_TEXT,"الراتب من الوظيفة السابقة منخفض جداً فتم اعطائي الحد الأعلى للزيادة بنسبة +60%")
replace negwhynot=1 if strpos(Q39_98_TEXT,"لم اتفاوض لابلاغي بزيادة الراتب بعد التقييم")
replace negwhynot=3 if strpos(Q39_98_TEXT,"My first overseas job in 1997. I was not sure about market position in KSA at the time of interview/selection")
replace negwhynot=3 if strpos(Q39_98_TEXT,"لم يكن لدي مقياس لتحديد الزيادة المالية المطلوبة و أيضاً كنت أخشى أن أفقد العرض الوظيفي بسبب التفاوض في الراتب وللأسف بدأت مع الشركة براتب بسيط تقريبا 1700 ريال لذلك كان سبب في ضعف صعود مرتبي أفضل من الجيل الجديد والعادة لدينا بالشركة اهذا راتبك وهذي تفاصيله فقط - لكن أنا راضي بما قسمه الله لي من النعم.") // assuming that the first listed reason is their top reason

// a person said they didn't negotiate the offer, yet in the answers said they did. We corrected their response
replace negcurrent=1 if strpos(Q39_98_TEXT,"قمت بالتفاوض ورفضو وكنت بحاجه للعمل")
replace negresult=0 if strpos(Q39_98_TEXT,"قمت بالتفاوض ورفضو وكنت بحاجه للعمل")
replace negwhynot=. if strpos(Q39_98_TEXT,"قمت بالتفاوض ورفضو وكنت بحاجه للعمل")
replace Q39_98_TEXT="" if strpos(Q39_98_TEXT,"قمت بالتفاوض ورفضو وكنت بحاجه للعمل")


* clean Q40
label define workinghours ///
1 "Less than 5 hours " ///
2 "5 Hours " ///
3 "6 Hours " ///
4 "7 Hours " ///
5 "8 Hours " ///
6 "More than 8 Hours " ///
97 "I do not know " ///
99 "I prefer not to answer this question "
encode Q40, gen(hours_contractual) label(workinghours)
label variable hours_contractual "Q40 What are your contractual hours per day in your current employment (excluding any paid or unpaid overtime)?"

* clean Q41
encode Q41, gen(hours_lastmonth) label(workinghours)
label variable hours_lastmonth "Q41 How many hours per day did work in your current employment in the past month (including overtime or extra hours)?"

* clean Q42
encode Q42, gen(hours_prefer) label(workinghours)
label variable hours_prefer "Q42 How many hours a day would you prefer to work?"
label define workinghours ///
1 "4 Hours or Less " ///
2 "5 Hours " ///
3 "6 Hours " ///
4 "7 Hours " ///
5 "8 Hours " ///
6 "9 Hours or more" ///
97 "I do not know " ///
99 "I prefer not to answer this question " ///
, modify

* clean Q45
encode Q45, gen(faircompper) label(yesnodontknow99)
label variable faircompper "Q45. Do you think you are compensated fairly compared to others doing similar work in this organization?"

* clean Q48
encode Q48, gen(careerdevdiscussions) label(yesnodontknow99)
label variable careerdevdiscussions "Q48. Has your immediate supervisor or manager discussed your career development needs with you during the year 2020?"

* clean Q49
encode Q49, gen(fairpromper) label(yesnodontknow99)
label variable fairpromper "Q49. Do you think you have the same opportunities for promotion as anyone else of your ability and experience?"


* Clean 64
label define wontresign ///
1 "Very likely (i.e., I will definitely stay)" ///
2 "Quite likely" ///
3 "Not likely" ///
4 "Not at all likely (i.e. I will definitely leave)" ///
99 "I prefer not to answer this question" 
encode Q64, gen (wontresign) label(wontresign)
label variable wontresign "Q64 How likely is it that you'll still be working for your current employer this time next year?"

* Clean 66
label define whyresignedbefore ///
1 "This is my first job" ///
2 "Accepted a job offer in another company" ///
3 "Conflict with other employees or management" ///
4 "I did not feel that I was being treated equally compared to other employees (in terms of career progression and/or compensation)" ///
5 "Desire for better opportunities to use skills and personal abilities" ///
6 "No career path" ///
7 "To continue education" ///
8 "Tend to domestic responsibilities" ///
98 "Other (Please specify):" ///
99 "I prefer not to answer this question"
encode Q66, gen(whyresignedbefore) label(whyresignedbefore)
label variable whyresignedbefore "Q66 What was the reason for you to quit your previous job?"

replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"لايوجد عمل سابق")
replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"أول عمل")
replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"أول عمل")
replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"first job")
replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"لم اعمل عمل سابق")
replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"COOP TRANING")
replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"Not applicable")
replace whyresignedbefore = 1 if strpos(Q66_98_TEXT,"لم اشتغل في شركه اخرى")
replace whyresignedbefore = 5 if strpos(Q66_98_TEXT,"الرغبة فى تغيير مجال العمل ")
replace whyresignedbefore = 7 if strpos(Q66_98_TEXT,"استكمال الدراسة")
replace whyresignedbefore = 4 if strpos(Q66_98_TEXT,"compaired to others")
replace Q66_98_TEXT="" if whyresignedbefore!=98

// drop Q4 Q10 Q10_98_TEXT Q12 Q12_98_TEXT Q14 Q16 Q33 Q36 Q37 Q38 Q39 Q39_98_TEXT 
// keep gender exptotal expcurrent edudegree educationmajor negbefore negcurrent negresult negwhynot Q39_98_TEXT


* Clean Q82
* assumptions: consider those who answered with "No" and "I don't know" on Question 82 as "No"

label define yesNo99 ///
1 "Yes" ///
0 "No" ///
99 "I prefer not to answer this question", replace

replace Q82_1="No" if Q82_1=="I do not know"
replace Q82_2="No" if Q82_2=="I do not know"
replace Q82_3="No" if Q82_3=="I do not know"

encode Q82_1, gen(harass_confident) label(yesNo99)
label variable harass_confident "Q82 Sex-based harassment reporting understanding: confidentiality of reporting"

encode Q82_2, gen(harass_resolution) label(yesNo99)
label variable harass_resolution "Q82 Sex-based harassment reporting understanding: resolution of sex-based harassment complaints"

encode Q82_3, gen(harass_penalties) label(yesNo99)
label variable harass_penalties "Q82 Sex-based harassment reporting understanding: penalties associated with sex-based harassment"

gen harass_any = 99 if harass_confident==99 & harass_resolution==99 & harass_penalties==99
replace harass_any="No":yesNo99 if harass_confident=="No":yesNo99 & harass_resolution=="No":yesNo99 &harass_penalties=="No":yesNo99
replace harass_any="Yes":yesNo99 if harass_confident=="Yes":yesNo99 | harass_resolution=="Yes":yesNo99 |harass_penalties=="Yes":yesNo99 
label values harass_any yesNo99

* Clean Q84
label define lovejob ///
1 "Never" ///
2 "Rarely" ///
3 "Sometimes" ///
4 "Most of the time" ///
5 "All of the time"
destring Q84, replace
recode Q84 (0=1) (1=2) (3=3) (4=4) (5=5), gen(lovejob) 
label values lovejob lovejob
label variable lovejob "Q84 Do you love your job?"

*********************************
* Export
*********************************

sort startdate_AST
gen comment = "" 
replace comment = "Before start of Takafu" if startdate_AST < tc(20jan2021 12:00:00) 
replace comment = "Low progress \ Completed in less than 8 min" if (progress <= 32 | duration <= 466) & comment=="" 
replace comment = "This is the same person who filled R_1g6mBG0uaZzcoSE" if id=="R_1rJ0CxYZPrux73o"
// export excel id company startdate_AST enddate_AST progress duration gender industry industry_emp surveyname comment using "$summary_file", sheet("emp (all)")  sheetreplace firstrow(varlabels)

replace comment = "This response is for an HR manager" if id=="R_1g6mBG0uaZzcoSE" | id=="R_3EXs0svH6uFCvBS" | id=="R_2ZR18IBATxTLhon"
replace comment = "This company was dropped based on team decision as they only have 1 completed employee response and no HR response" if company=="Saudi Aramco Mobil Refinery Company"
replace comment = "This company dropped" if company=="SAAB"

* (4) drop invalid responses
drop if company == "Test" // drop 68 test responses

// drop HR manager who filled employee survey by mistake
drop if id=="R_1g6mBG0uaZzcoSE" // STC Channels, filling date
drop if id=="R_3EXs0svH6uFCvBS" // Munch by gender, years of experiance, and managment level
drop if id=="R_2ZR18IBATxTLhon" // Majid by HR phone number, and gender

drop if company=="Saudi Aramco Mobil Refinery Company"
drop if company=="SABB"

keep if Consent == "Yes" // drop 19 nonconsenting employees
drop Consent

// drop if startdate_AST < tc(20jan2021 00:00:00) // drop test cases before start date
// sort company

save "$emp_dta/emp_data.dta", replace
// export excel using "$emp_dta/emp_data.xlsx", sheet("emp (after drop)") sheetreplace firstrow(varlabels)

// export excel id company startdate_AST enddate_AST progress duration gender industry industry_emp surveyname comment using "$summary_file", sheet("emp (after drop)")  sheetreplace firstrow(varlabels)


// TODO: remove temp directory


********************************************************************************
* SECTION 3: GENERATE SUMMARY TABLE
********************************************************************************

use "$emp_dta/emp_data.dta", replace

encode company, gen(temp)
collapse (firstnm) company (count) industry (sum) finished, by(temp)
drop temp
rename industry survey_started
rename finished survey_completed

merge 1:1 company using "$hr_dta/hr_data.dta", keepusing(industry progress scorecard partner)
label variable industry "Q3 Industry, as reported by HR"
assert _merge!=1 // all qualtrics responses were linked
drop _merge

// set variables that don't exist in hr or employee to zero
replace survey_started=0 if survey_started==.
replace survey_completed=0 if survey_completed==.
replace progress=0 if progress==.

gen status = "Completed"
replace status = "Dropped" if company=="SABB"
replace status = "No/Incomplete HR" if company=="Saudi Aramco Mobil Refinery Company" | company=="Zain" | company=="Latham Watkins" | company =="Alwashim Poultry"

gen hr_comment = ""
replace hr_comment = "No HR response." if progress==0
replace hr_comment = "Incomplete HR response." if progress<100 & progress>0
gen emp_comment = ""
replace emp_comment = "No employee responses." if survey_completed==0
replace emp_comment = "One employee response." if survey_completed==1
egen comment = concat(hr_comment emp_comment), punct(" ")
drop *_comment
replace comment = "Survey in progress" if company== "STC Channels"
//replace hr_comment = "HR is filling some missing questions. " if company== "PepsiCo"
replace comment = "No HR response, no employee responses" if progress==0 & survey_completed==0 & comment==""
replace comment = "We need to verify the industry" if company == "Olayan Group - Coca Cola Bottling Company Saudi Arabia (CCBCSA)" | company== "Olayan Group - Olayan Food Services (OFS)"
replace comment = "SABB dropped" if company == "SABB" 
replace comment = "Seera Group - Almosafer and Discover Saudi" if company == "Almosafer and Discover Saudi surveys were merged, similar industries, same holding. Very few employees filled the survey from Discover Saudi" 
replace comment = "Almosafer and Discover Saudi surveys were merged, similar industries, same holding. Very few employees filled the survey from Discover Saudi" if company == "Seera Group - Almosafer and Discover Saudi" 
replace comment = "Seera Holding scorecard should reflect the response of each unit" if company=="Seera Group Holding" 

label var company "Comapny"
label var industry "Industry, needs verification"
label var progress "HR Progress"
label var progress "HR Progress"
label var survey_started "# started employee surveys"
label var survey_completed "# completed employee surveys"
label var scorecard "Requested Scorecard"
label var partner "Partner of Alnahda"
label var status "Status"
label var comment "Commnets"
export excel company industry progress survey_started survey_completed   scorecard partner status comment using "$summary_file", sheet("summary") sheetreplace firstrow(varlabels)


********************************************************************************
* SECTION 4: CLEAN SCORECARD DATA
********************************************************************************

**********************
* Clean scorecard data
**********************
// At the moment, I clean only data that I use in the scorecard. Data that I haven't cleaned are indicated in the code below.

use "$hr_dta/hr_data.dta", clear
egen companyid = group(company) // more to clean hr
drop if startdate_AST==.

// TODO: cleaning of variables Q5_1 Q5_2 Q5_3 and ensure company chose the right industry (Q5_1-BE)

label define yesNo99 ///
1 "Yes" ///
2 "No" ///
99 "I prefer not to answer this question"

/*
preserve 
reshape long Q6_, i(companyid) j(comtype2)
drop if missing(Q6_)
rename Q6_ comtype
tab comtype
tab2xl comtype using comtype, col(1) row(1)
restore
*/


// preserve 
// tab2xl comsize using comsize, col(1) row(1)
// restore


label define gender_owner ///
1 "Man's name" ///
2 "Woman's name" ///
97 "I do not know" ///
99 "I prefer not to answer this question" 
encode Q9, gen(gender_owner) label(gender_owner)
label variable gender_owner "Q9 Company is registered under"


* (4) Clean policies of company
label define compolicy ///
1 "Yes" ///
2 "No" ///
99 "I prefer not to answer this question"

encode Q12_1, gen(pol_recruitment) label(compolicy)
label variable pol_recruitment "Q12 Presence of recruitment policies /strategies supporting gender equality"

encode Q12_2, gen(pol_promotions) label(compolicy)
label variable pol_promotions "Q12 Presence of promotions policies/strategies supporting gender equality"

encode Q12_3, gen(pol_retention) label(compolicy)
label variable pol_retention "Q12 Presence of retention policies/strategies supporting gender equality"

encode Q12_4, gen(pol_training) label(compolicy)
label variable pol_training "Q12 Presence of training  policies/strategies supporting gender equality"

encode Q12_5, gen(pol_payEquity) label(compolicy)
label variable pol_payEquity "Q12 Presence of policies/strategies with gender pay equity objectives"

encode Q12_6, gen(pol_flexibleWork) label(compolicy)
label variable pol_flexibleWork "Q12 Presence of flexible working arrangements policies/strategies"

encode Q12_7, gen(pol_family) label(compolicy)
label variable pol_family "Q12 Presence of caring policies/strategies to support employees with family"

encode Q12_8, gen(pol_sexHarass) label(compolicy)
label variable pol_sexHarass "Q12 Presence of sex-based harassment prevention policies/strategies"

rename Q13 example_recruitment
replace example_recruitment="Not applicable" if pol_recruitment!="Yes":compolicy
label variable example_recruitment "Q13 Example of recruitment policies /strategies supporting gender equality"

rename Q14 example_promotions
replace example_promotions="Not applicable" if pol_promotions!="Yes":compolicy
label variable example_promotions "Q14 Example of promotions policies/strategies supporting gender equality"

rename Q15 example_retention
replace example_retention="Not applicable" if pol_retention!="Yes":compolicy
label variable example_retention "Q15 Example of retention policies/strategies supporting gender equality"

rename Q16 example_training
replace example_training="Not applicable" if pol_training!="Yes":compolicy
label variable example_training "Q16 Example of training  policies/strategies supporting gender equality"

rename Q17 example_payEquity
replace example_payEquity="Not applicable" if pol_payEquity!="Yes":compolicy
label variable example_payEquity "Q17 Example of policies/strategies with gender pay equity objectives"

rename Q18 example_flexibleWork
replace example_flexibleWork="Not applicable" if pol_flexibleWork!="Yes":compolicy
label variable example_flexibleWork "Q18 Example of flexible working arrangements policies/strategies"

rename Q19 example_family
replace example_family="Not applicable" if pol_family!="Yes":compolicy
label variable example_family "Q19 Example of caring policies/strategies to support employees with family"

rename Q20 example_sexHarass
replace example_sexHarass="Not applicable" if pol_sexHarass!="Yes":compolicy
label variable example_sexHarass "Q20 Example of sex-based harassment prevention policies/strategies"

// a company flipped there responses
gen temp = example_recruitment if id=="R_334iD3ghOk8nE3W"
replace example_recruitment = example_retention if id=="R_334iD3ghOk8nE3W"
replace example_retention = temp if id=="R_334iD3ghOk8nE3W"
drop temp

label define compolicy ///
1 "Yes" ///
2 "No" ///
99 "NA", replace


label define verified_policy ///
1 "Verified" ///
2 "Unverified" ///
3 "NA"

encode(verified_recruitment_), gen(verified_recruitment) label(verified_policy)
label variable verified_recruitment "Is the recruitment policy/strategy example valid?"

encode(verified_promotions_), gen(verified_promotions) label(verified_policy)
label variable verified_recruitment "Is the promotions policy/strategy example valid?"

encode(verified_retention_), gen(verified_retention) label(verified_policy)
label variable verified_retention "Is the retention policy/strategy example valid?"

encode(verified_training_), gen(verified_training) label(verified_policy)
label variable verified_training "Is the training policy/strategy example valid?"

encode(verified_payEquity_), gen(verified_payEquity) label(verified_policy)
label variable verified_payEquity "Is the pay equity policy/strategy example valid?"

encode(verified_flexibleWork_), gen(verified_flexibleWork) label(verified_policy)
label variable verified_flexibleWork "Is the flexible working arrangement policy/strategy example valid?"

encode(verified_family_), gen(verified_family) label(verified_policy)
label variable verified_family "Is the family/caring policies/strategies example valid?"

encode(verified_sexHarass_), gen(verified_sexHarass) label(verified_policy)
label variable verified_sexHarass "Is the sex-based harassment prevention policies/strategies example valid?"

// TODO: cleaning of variables Q21 - Q28_98_TEXT

* Clean Q28
replace pol_sexHarass="Yes":compolicy if Q28_98_TEXT=="published and guaranteed by HRMSD"
replace Q28="" if Q28_98_TEXT=="published and guaranteed by HRMSD"
replace example_sexHarass="published and guaranteed by HRMSD" if Q28_98_TEXT=="published and guaranteed by HRMSD"
replace verified_sexHarass_="Unverified" if Q28_98_TEXT=="published and guaranteed by HRMSD"
replace verified_sexHarass="Unverified":verified_policy if Q28_98_TEXT=="published and guaranteed by HRMSD"
replace Q28_98_TEXT="" if Q28_98_TEXT=="published and guaranteed by HRMSD"

encode(Q28), gen(harass_whynot) 
label variable harass_whynot "Q28 Why is there no formal policy/ strategy in place on sex-based harassment preventation?"

encode(Q29_1), gen(harass_present) label(yesNo99)
encode(Q29_2), gen(harass_investigate) label(yesNo99)
label variable harass_present "Presenting complaints"
label variable harass_investigate "Investigating complaints"
// TODO: cleaning of variables  Q30
/* no number of employees
company
Schlumberger Middle East
Al Rashid Trading and Contracting Company
The Healthy Home
SABB
Munch Bakery
Juffali Industrial Products Company (JIPCO)
Alwashim Poultry
Samara
Cisco
Banque Saudi Fransi
Nesma Holding - Nesma & Partners
GASCO
SALIC
STC Solutions
*/

label define nitaqat ///
1 "Platinum" ///
2 "High Green" ///
3 "Medium Green " ///
4 "Low Green " ///
5 "Yellow " ///
97 "I do not know " ///
99 "I prefer not to answer this question (99)" 
encode Q30, gen(nitaqat) label(nitaqat)
label variable nitaqat "Q30 What is your Nitaqat color category? (Note: Nitaqat program is the Saudization initiative"

* (5) Clean number of employees
destring Q31_*, replace
rename Q31_1_1 full_sa_m
rename Q31_1_2 full_nonsa_m
rename Q31_1_3 full_sa_f
rename Q31_1_4 full_nonsa_f
rename Q31_2_1 part_sa_m
rename Q31_2_2 part_nonsa_m
rename Q31_2_3 part_sa_f
rename Q31_2_4 part_nonsa_f
rename Q31_3_1 sa_m
rename Q31_3_2 nonsa_m
rename Q31_3_3 sa_f
rename Q31_3_4 nonsa_f

label variable full_sa_m "Q31 Number of full-time Saudi men"
label variable full_nonsa_m "Q31 Number of full-time non-Saudi men"
label variable full_sa_f  "Q31 Number of full-time Saudi women"
label variable full_nonsa_f "Q31 Number of full-time non-Saudi women"
label variable part_sa_m  "Q31 Number of part-time Saudi men"
label variable part_nonsa_m "Q31 Number of part-time non-Saudi men"
label variable part_sa_f  "Q31 Number of part-time Saudi women"
label variable part_nonsa_f "Q31 Number of part-time non-Saudi women"
label variable sa_m  "Q31 Total number of Saudi men"
label variable nonsa_m  "Q31 Total number of non-Saudi men"
label variable sa_f  "Q31 Total number of Saudi women"
label variable nonsa_f  "Q31 Total number of non-Saudi women"

// calculate TODO numbers of employees if possible
replace part_sa_m = 0 if sa_m!=. & full_sa_m==sa_m & part_sa_m==. 
replace part_sa_f = 0 if sa_f!=. & full_sa_f==sa_f & part_sa_f==. 
replace part_nonsa_m = 0 if nonsa_m!=. & full_nonsa_m==nonsa_m & part_nonsa_m==. 
replace part_nonsa_f = 0 if nonsa_f!=. & full_nonsa_f==nonsa_f & part_nonsa_f==. 
replace sa_m = full_sa_m + part_sa_m if (sa_m==.) | (sa_m==0 & (full_sa_m!=0|part_sa_m!=0))
replace sa_f = full_sa_f + part_sa_f if (sa_f==.) | (sa_f==0 & (full_sa_f!=0|part_sa_f!=0))
replace nonsa_m = full_nonsa_m + part_nonsa_m if (nonsa_m==.) | (nonsa_m==0 & (full_nonsa_m!=0|part_nonsa_m!=0))
replace nonsa_f = full_nonsa_f + part_nonsa_f if nonsa_f==. | (nonsa_f==0 & (full_nonsa_f!=0|part_nonsa_f!=0))
gen size_recal = sa_m + sa_f + nonsa_m + nonsa_f


replace full_nonsa_f = 0 if company=="Alturki Holding"

* (6) Clean number of employees in managerial and nonmanagerial positions
destring Q32_*, replace
rename Q32_1_1 mngbrd_sa_m
rename Q32_1_2 mngbrd_nonsa_m
rename Q32_1_3 mngbrd_sa_f
rename Q32_1_4 mngbrd_nonsa_f
rename Q32_2_1 mngexc_sa_m
rename Q32_2_2 mngexc_nonsa_m
rename Q32_2_3 mngexc_sa_f
rename Q32_2_4 mngexc_nonsa_f
rename Q32_3_1 mngmid_sa_m
rename Q32_3_2 mngmid_nonsa_m
rename Q32_3_3 mngmid_sa_f
rename Q32_3_4 mngmid_nonsa_f
rename Q32_4_1 mngfirst_sa_m
rename Q32_4_2 mngfirst_nonsa_m
rename Q32_4_3 mngfirst_sa_f
rename Q32_4_4 mngfirst_nonsa_f
rename Q32_5_1 nonmng_sa_m
rename Q32_5_2 nonmng_nonsa_m
rename Q32_5_3 nonmng_sa_f
rename Q32_5_4 nonmng_nonsa_f
label variable mngbrd_sa_m "Q32 Number of board of directors Saudi men" 
label variable mngbrd_nonsa_m "Q32 Number of board of directors non-Saudi men" 
label variable mngbrd_sa_f "Q32 Number of board of directors Saudi women" 
label variable mngbrd_nonsa_f "Q32 Number of board of directors non-Saudi women" 
label variable mngexc_sa_m "Q32 Number of executives/directors Saudi men" 
label variable mngexc_nonsa_m "Q32 Number of executives/directors non-Saudi men" 
label variable mngexc_sa_f "Q32 Number of executives/directors Saudi women" 
label variable mngexc_nonsa_f "Q32 Number of executives/directors non-Saudi women" 
label variable mngmid_sa_m "Q32 Number of middle-management Saudi men" 
label variable mngmid_nonsa_m "Q32 Number of middle-management non-Saudi men" 
label variable mngmid_sa_f "Q32 Number of middle-management Saudi women" 
label variable mngmid_nonsa_f "Q32 Number of middle-management non-Saudi women" 
label variable mngfirst_sa_m "Q32 Number of first-level management Saudi men" 
label variable mngfirst_nonsa_m "Q32 Number of first-level management non-Saudi men" 
label variable mngfirst_sa_f "Q32 Number of first-level management Saudi women" 
label variable mngfirst_nonsa_f "Q32 Number of first-level management non-Saudi women" 
label variable nonmng_sa_m "Q32 Number of non-management Saudi men" 
label variable nonmng_nonsa_m "Q32 Number of non-management non-Saudi men" 
label variable nonmng_sa_f "Q32 Number of non-management Saudi women" 
label variable nonmng_nonsa_f "Q32 Number of non-management non-Saudi women" 



// TODO: cleaning of variables Q33_1 - Q35_8_99
* Clean Q33
replace Q33_5="Women prefer short and flexible working hours" if Q33_98_TEXT=="Working in remote location and shifts."
replace Q33_7="Lack of mobility (i.e. commute to work, traveling for work)" if Q33_98_TEXT=="Working in remote location and shifts."
replace Q33_98="" if Q33_98_TEXT=="Working in remote location and shifts."
replace Q33_98_TEXT="" if Q33_98_TEXT=="Working in remote location and shifts."

replace Q33_1="Men and Women are equally represented in this organization" if Q33_98_TEXT=="لا يوجد "
replace Q33_98="" if Q33_98_TEXT=="لا يوجد "
replace Q33_98_TEXT="" if Q33_98_TEXT=="لا يوجد "

replace Q33_1="Men and Women are equally represented in this organization" if Q33_98_TEXT=="لايوجد أي معوقات الحمدلله "
replace Q33_98="" if Q33_98_TEXT=="لايوجد أي معوقات الحمدلله "
replace Q33_98_TEXT="" if Q33_98_TEXT=="لايوجد أي معوقات الحمدلله "

replace Q33_1="Men and Women are equally represented in this organization" if Q33_98_TEXT=="لا تجد عوائق"
replace Q33_98="" if Q33_98_TEXT=="لا تجد عوائق"
replace Q33_98_TEXT="" if Q33_98_TEXT=="لا تجد عوائق"

replace Q33_1="Men and Women are equally represented in this organization" if Q33_98_TEXT=="لايوجد اي عوائق"
replace Q33_98="" if Q33_98_TEXT=="لايوجد اي عوائق"
replace Q33_98_TEXT="" if Q33_98_TEXT=="لايوجد اي عوائق"

replace Q33_1="Men and Women are equally represented in this organization" if Q33_98_TEXT=="We don't have challenges "
replace Q33_98="" if Q33_98_TEXT=="We don't have challenges "
replace Q33_98_TEXT="" if Q33_98_TEXT=="We don't have challenges "

replace Q33_1="Men and Women are equally represented in this organization" if Q33_98_TEXT=="لا يوجد عائق"
replace Q33_98="" if Q33_98_TEXT=="لا يوجد عائق"
replace Q33_98_TEXT="" if Q33_98_TEXT=="لا يوجد عائق"

replace Q33_98="" if Q33_98_TEXT=="ندعم توظيف النساء"
replace Q33_98_TEXT="" if Q33_98_TEXT=="ندعم توظيف النساء"

replace Q33_9 = "Women have less work experience" if Q33_98_TEXT=="Women are not sure if the career they want to pursue and not very familiar with consultancy industry"

renvars Q33_1-Q33_11 \ repequal repsuited replegal repstigma rephours rephirecost repmobility repedu repexp repdiscri repfamsupport

egen temp = concat(repequal repsuited replegal repstigma rephours rephirecost repmobility repedu repexp repdiscri repfamsupport)

gen repequal_yn = "No":yesNo99 if temp!=""
replace repequal_yn = . if Q33_99!=""
replace repequal_yn = "Yes":yesNo99 if repequal!=""
label values repequal_yn yesNo99

gen repsuited_yn = "No":yesNo99 if temp!=""
replace repsuited_yn = . if Q33_99!=""
replace repsuited_yn = "Yes":yesNo99 if repsuited!=""
label values repsuited_yn yesNo99

gen replegal_yn = "No":yesNo99 if temp!=""
replace replegal_yn = . if Q33_99!=""
replace replegal_yn = "Yes":yesNo99 if replegal!=""
label values replegal_yn yesNo99

gen repstigma_yn = "No":yesNo99 if temp!=""
replace repstigma_yn = . if Q33_99!=""
replace repstigma_yn = "Yes":yesNo99 if repstigma!=""
label values repstigma_yn yesNo99

gen rephours_yn = "No":yesNo99 if temp!=""
replace rephours_yn = . if Q33_99!=""
replace rephours_yn = "Yes":yesNo99 if rephours!=""
label values rephours_yn yesNo99

gen rephirecost_yn = "No":yesNo99 if temp!=""
replace rephirecost_yn = . if Q33_99!=""
replace rephirecost_yn = "Yes":yesNo99 if rephirecost!=""
label values rephirecost_yn yesNo99

gen repmobility_yn = "No":yesNo99 if temp!=""
replace repmobility_yn = . if Q33_99!=""
replace repmobility_yn = "Yes":yesNo99 if repmobility!=""
label values repmobility_yn yesNo99

gen repedu_yn = "No":yesNo99 if temp!=""
replace repedu_yn = . if Q33_99!=""
replace repedu_yn = "Yes":yesNo99 if repedu!=""
label values repedu_yn yesNo99

gen repexp_yn = "No":yesNo99 if temp!=""
replace repexp_yn = . if Q33_99!=""
replace repexp_yn = "Yes":yesNo99 if repexp!=""
label values repexp_yn yesNo99

gen repdiscri_yn = "No":yesNo99 if temp!=""
replace repdiscri_yn = . if Q33_99!=""
replace repdiscri_yn = "Yes":yesNo99 if repdiscri!=""
label values repdiscri_yn yesNo99

gen repfamsupport_yn = "No":yesNo99 if temp!=""
replace repfamsupport_yn = 99 if Q33_99!=""
replace repfamsupport_yn = "Yes":yesNo99 if repfamsupport!=""
label values repfamsupport_yn yesNo99

drop temp

* Clean Q34
destring Q34_1_1 Q34_1_2 Q34_1_3 Q34_1_4 Q34_2_1 Q34_2_2 Q34_2_3 Q34_2_4 Q34_3_1 Q34_3_2 Q34_3_3 Q34_3_4 Q34_4_1 Q34_4_2 Q34_4_3 Q34_4_4, gen(training_mngnone_sa_m training_mngnone_nonsa_m training_mngnone_sa_f training_mngnone_nonsa_f training_mngfirst_sa_m training_mngfirst_nonsa_m training_mngfirst_sa_f training_mngfirst_nonsa_f training_mngmid_sa_m training_mngmid_nonsa_m training_mngmid_sa_f training_mngmid_nonsa_f training_mngsenior_sa_m training_mngsenior_nonsa_m training_mngsenior_sa_f training_mngsenior_nonsa_f)

label variable training_mngnone_sa_m "Q34 Number of participants in training: Non-management Saudi Men"
label variable training_mngnone_nonsa_m "Q34 Number of participants in training: Non-management Non-Saudi Men"
label variable training_mngnone_sa_f "Q34 Number of participants in training: Non-management Saudi Women"
label variable training_mngnone_nonsa_f "Q34 Number of participants in training: Non-management Non-Saudi Women"
label variable training_mngfirst_sa_m "Q34 Number of participants in training: First-level Management Saudi Men"
label variable training_mngfirst_nonsa_m "Q34 Number of participants in training: First-level Management Non-Saudi Men"
label variable training_mngfirst_sa_f "Q34 Number of participants in training: First-level Management Saudi Women"
label variable training_mngfirst_nonsa_f "Q34 Number of participants in training: First-level Management Non-Saudi Women"
label variable training_mngmid_sa_m "Q34 Number of participants in training: Middle-Management Saudi Men"
label variable training_mngmid_nonsa_m "Q34 Number of participants in training: Middle-Management Non-Saudi Men"
label variable training_mngmid_sa_f "Q34 Number of participants in training: Middle-Management Saudi Women"
label variable training_mngmid_nonsa_f "Q34 Number of participants in training: Middle-Management Non-Saudi Women"
label variable training_mngsenior_sa_m "Q34 Number of participants in training: Senior-Management Saudi Men"
label variable training_mngsenior_nonsa_m "Q34 Number of participants in training: Senior-Management Non-Saudi Men"
label variable training_mngsenior_sa_f "Q34 Number of participants in training: Senior-Management Saudi Women"
label variable training_mngsenior_nonsa_f "Q34 Number of participants in training: Senior-Management Non-Saudi Women"

* Clean Q35
renvars Q35_1_1 Q35_1_2 Q35_1_99 \ skill_math_men skill_math_women skill_math_99
renvars Q35_2_1 Q35_2_2 Q35_2_99 \ skill_tech_men skill_tech_women skill_tech_99
renvars Q35_3_1 Q35_3_2 Q35_3_99 \ skill_writing_men skill_writing_women skill_writing_99
renvars Q35_4_1 Q35_4_2 Q35_4_99 \ skill_lang_men skill_lang_women skill_lang_99
renvars Q35_5_1 Q35_5_2 Q35_5_99 \ skill_manage_men skill_manage_women skill_manage_99
renvars Q35_6_1 Q35_6_2 Q35_6_99 \ skill_financial_men skill_financial_women skill_financial_99
renvars Q35_7_1 Q35_7_2 Q35_7_99 \ skill_sales_men skill_sales_women skill_sales_99
renvars Q35_8_1 Q35_8_2 Q35_8_99 \ skill_design_men skill_design_women skill_design_99

gen skill_math_women_yn = "No":yesNo99 if skill_math_men!=""
replace skill_math_women_yn = "Yes":yesNo99 if skill_math_women!=""
label values skill_math_women_yn yesNo99

gen skill_tech_women_yn = "No":yesNo99 if skill_tech_men!=""
replace skill_tech_women_yn = "Yes":yesNo99 if skill_tech_women!=""
label values skill_tech_women_yn yesNo99

gen skill_writing_women_yn = "No":yesNo99 if skill_writing_men!=""
replace skill_writing_women_yn = "Yes":yesNo99 if skill_writing_women!=""
label values skill_writing_women_yn yesNo99

gen skill_lang_women_yn = "No":yesNo99 if skill_lang_men!=""
replace skill_lang_women_yn = "Yes":yesNo99 if skill_lang_women!=""
label values skill_lang_women_yn yesNo99

gen skill_manage_women_yn = "No":yesNo99 if skill_manage_men!=""
replace skill_manage_women_yn = "Yes":yesNo99 if skill_manage_women!=""
label values skill_manage_women_yn yesNo99

gen skill_financial_women_yn = "No":yesNo99 if skill_financial_men!=""
replace skill_financial_women_yn = "Yes":yesNo99 if skill_financial_women!=""
label values skill_financial_women_yn yesNo99

gen skill_sales_women_yn = "No":yesNo99 if skill_sales_men!=""
replace skill_sales_women_yn = "Yes":yesNo99 if skill_sales_women!=""
label values skill_sales_women_yn yesNo99

gen skill_design_women_yn = "No":yesNo99 if skill_design_men!=""
replace skill_design_women_yn = "Yes":yesNo99 if skill_design_women!=""
label values skill_design_women_yn yesNo99


assert skill_math_men=="" & skill_math_women=="" if skill_math_99!=""
assert skill_tech_men=="" & skill_tech_women=="" if skill_tech_99!=""
assert skill_writing_men=="" & skill_writing_women=="" if skill_writing_99!=""
assert skill_lang_men=="" & skill_lang_women=="" if skill_lang_99!=""
assert skill_manage_men=="" & skill_manage_women=="" if skill_manage_99!=""
assert skill_financial_men=="" & skill_financial_women=="" if skill_financial_99!=""
assert skill_sales_men=="" & skill_sales_women=="" if skill_sales_99!=""
assert skill_design_men=="" & skill_design_women=="" if skill_design_99!=""

* Clean Q36
destring Q36_*, gen(wage_sa_m wage_sa_f wage_nonsa_m wage_nonsa_f)
label variable wage_sa_m "Q36 Average monthly wage for Saudi men" 
label variable wage_sa_f "Q36 Average monthly wage for Saudi women" 
label variable wage_nonsa_m "Q36 Average monthly wage for non-Saudi men" 
label variable wage_nonsa_f "Q36 Average monthly wage for non-Saudi women"

// treat 0 average wages as TODO data
replace wage_sa_m=. if wage_sa_m==0
replace wage_sa_f=. if wage_sa_f==0
replace wage_nonsa_m=. if wage_nonsa_m==0
replace wage_nonsa_f=. if wage_nonsa_f==0

// correct 12K to 12000
replace wage_sa_m = wage_sa_m*1000 if wage_sa_m<100
replace wage_sa_f = wage_sa_f*1000 if wage_sa_f<100
replace wage_nonsa_m = wage_nonsa_m*1000 if wage_nonsa_m<100
replace wage_nonsa_f = wage_nonsa_f*1000 if wage_nonsa_f<100


* Clean Q37
destring Q37_*, gen(benefits_sa_m benefits_sa_f benefits_nonsa_m benefits_nonsa_f)
// tabstat benefits_* if benefits_sa_f<100 & benefits_sa_f!=0, by(company)
replace benefits_sa_m = benefits_sa_m*1000 if benefits_sa_m<100
replace benefits_sa_f = benefits_sa_f*1000 if benefits_sa_f<100
replace benefits_nonsa_m = benefits_nonsa_m*1000 if benefits_nonsa_m<100
replace benefits_nonsa_f = benefits_nonsa_f*1000 if benefits_nonsa_f<100
/*
TODO: correct benefits for these companies 
Olayan Group - Olayan Food Services (OFS)
Endeavor
Alturki Holding
*/

* Clean Q38
replace Q38_1="There is no wage gap in this organization" if Q38_98_TEXT=="لا يوجد اختلاف"
replace Q38_98="" if Q38_98_TEXT=="لا يوجد اختلاف"
replace Q38_98_TEXT="" if Q38_98_TEXT=="لا يوجد اختلاف"

replace Q38_1="There is no wage gap in this organization" if Q38_98_TEXT=="لا يوجد اختلاف "
replace Q38_98="" if Q38_98_TEXT=="لا يوجد اختلاف "
replace Q38_98_TEXT="" if Q38_98_TEXT=="لا يوجد اختلاف "

replace Q38_1="There is no wage gap in this organization" if Q38_98_TEXT=="لا يوجد فرق في الرواتب بين النساء والرجال في نفس المسمى الوظيفي "
replace Q38_98="" if Q38_98_TEXT=="لا يوجد فرق في الرواتب بين النساء والرجال في نفس المسمى الوظيفي "
replace Q38_98_TEXT="" if Q38_98_TEXT=="لا يوجد فرق في الرواتب بين النساء والرجال في نفس المسمى الوظيفي "

renvars Q38_1-Q38_99 \ gapnone gapunderval gaprespon gaplikely gaphours gapfewerwomen gapmobility gapmismatchedu gapexp gapdisc gapother gapnoanswer

* Clean Q39
renvars Q39_1_* \ benefits_schooltuition_men benefits_schooltuition_women benefits_schooltuition_none
renvars Q39_2_* \ benefits_childallow_men benefits_childallow_women benefits_childallow_none
renvars Q39_3_* \ benefits_childonsite_men benefits_childonsite_women benefits_childonsite_none
renvars Q39_4_* \ benefits_other_men benefits_other_women benefits_other_none benefits_other_label // TODO: recode with others

egen temp = concat(benefits_schooltuition_none benefits_schooltuition_men)
gen benefits_schooltuition_women2 = "No":yesNo99 if temp!=""
replace benefits_schooltuition_women2 = "Yes":yesNo99 if benefits_schooltuition_women!=""
label values benefits_schooltuition_women2 yesNo99
drop temp

egen temp = concat(benefits_childallow_none benefits_childallow_men)
gen benefits_childallow_women2 = "No":yesNo99 if temp!=""
replace benefits_childallow_women2 = "Yes":yesNo99 if benefits_childallow_women!=""
label values benefits_childallow_women2 yesNo99
drop temp

egen temp = concat(benefits_childonsite_none benefits_childonsite_men)
gen benefits_childonsite_women2 = "No":yesNo99 if temp!=""
replace benefits_childonsite_women2 = "Yes":yesNo99 if benefits_childonsite_women!=""
label values benefits_childonsite_women2 yesNo99
drop temp


* Clean Q40
// assumption: no collected data means no publication. 
// publication mean they must collected data
renvars Q40_1_1 - Q40_1_3 \ datagen_col datagen_pub datagen_none
renvars Q40_2_1 - Q40_2_3 \ dataapp_col dataapp_pub dataapp_none
renvars Q40_3_1 - Q40_3_3 \ datahire_col datahire_pub datahire_none
renvars Q40_4_1 - Q40_4_3 \ dataprom_col dataprom_pub dataprom_none
renvars Q40_5_1 - Q40_5_3 \ datawage_col datawage_pub datawage_none
renvars Q40_6_1 - Q40_6_3 \ dataresign_col dataresign_pub dataresign_none
//Other (Please specify): (8)

replace datagen_col="Collect Data" if datagen_pub!=""
replace dataapp_col="Collect Data" if dataapp_pub!=""
replace datahire_col="Collect Data" if datahire_pub!=""
replace dataprom_col="Collect Data" if dataprom_pub!=""
replace datawage_col="Collect Data" if datawage_pub!=""
replace dataresign_col="Collect Data" if dataresign_pub!=""

assert datagen_none=="" if datagen_col!="" | datagen_pub!=""
assert dataapp_none=="" if dataapp_col!="" | dataapp_pub!=""
assert datahire_none=="" if datahire_col!="" | datahire_pub!=""
assert dataprom_none=="" if dataprom_col!="" | dataprom_pub!=""
assert datawage_none=="" if datawage_col!="" | datawage_pub!=""
assert dataresign_none=="" if dataresign_col!="" | dataresign_pub!=""

label define datacolpub ///
0 "None" ///
1 "Collect only" ///
2 "Collect and publish"

gen datagen_score = 0 if datagen_none!=""
replace datagen_score = 1 if datagen_col!=""
replace datagen_score = 2 if datagen_pub!=""
label values datagen_score datacolpub

gen dataapp_score = 0 if dataapp_none!=""
replace dataapp_score = 1 if dataapp_col!=""
replace dataapp_score = 2 if dataapp_pub!=""
label values dataapp_score datacolpub

gen datahire_score = 0 if datahire_none!=""
replace datahire_score = 1 if datahire_col!=""
replace datahire_score = 2 if datahire_pub!=""
label values datahire_score datacolpub

gen dataprom_score = 0 if dataprom_none!=""
replace dataprom_score = 1 if dataprom_col!=""
replace dataprom_score = 2 if dataprom_pub!=""
label values dataprom_score datacolpub

gen datawage_score = 0 if datawage_none!=""
replace datawage_score = 1 if datawage_col!=""
replace datawage_score = 2 if datawage_pub!=""
label values datawage_score datacolpub

gen dataresign_score = 0 if dataresign_none!=""
replace dataresign_score = 1 if dataresign_col!=""
replace dataresign_score = 2 if dataresign_pub!=""
label values dataresign_score datacolpub

gen datascore = datagen_score + dataapp_score + datahire_score + dataprom_score + datawage_score + dataresign_score

* Clean Q41
replace Q41="Yes" if Q41=="Yes "
encode Q41, gen(analyzepayroll) label(yesNo99)
label variable analyzepayroll "Q41 Analyzed payroll to determine if there are gender gaps"

* Clean Q42 // left empty by all
assert Q42_1=="" & Q42_1_TEXT=="" & Q42_2=="" & Q42_2_TEXT==""


* Clean Q43
replace Q43_1 = subinstr(Q43_1, " Hours", "", .)
replace Q43_2 = subinstr(Q43_2, " Hours", "", .)
destring Q43_*, gen(workhrs_full_m workhrs_full_f)
label variable workhrs_full_m "Q43 Average working hours for full-time male employees"
label variable workhrs_full_f "Q43 Average working hours for full-time female employees"

* Clean Q44
renvars Q44_1_* \ respons_overtime_men respons_overtime_women respons_overtime_99 respons_overtime_na
renvars Q44_2_* \ respons_travel_men respons_travel_women respons_travel_99 respons_travel_na
renvars Q44_3_* \ respons_field_men respons_field_women respons_field_99 respons_field_na
renvars Q44_4_* \ respons_night_men respons_night_women respons_night_99 respons_night_na
renvars Q44_5_* \ respons_conf_men respons_conf_women respons_conf_99 respons_conf_na

gen respons_overtime_women_yn = "No":yesNo99 if respons_overtime_men!=""
replace respons_overtime_women_yn = "No":yesNo99 if respons_overtime_women!=""
label values respons_overtime_women_yn yesNo99

gen respons_travel_women_yn = "No":yesNo99 if respons_travel_men!=""
replace respons_travel_women_yn = "No":yesNo99 if respons_travel_women!=""
label values respons_travel_women_yn yesNo99

gen respons_field_women_yn = "No":yesNo99 if respons_field_men!=""
replace respons_field_women_yn = "No":yesNo99 if respons_field_women!=""
label values respons_field_women_yn yesNo99

gen respons_night_women_yn = "No":yesNo99 if respons_night_men!=""
replace respons_night_women_yn = "No":yesNo99 if respons_night_women!=""
label values respons_night_women_yn yesNo99

gen respons_conf_women_yn = "No":yesNo99 if respons_conf_men!=""
replace respons_conf_women_yn = "No":yesNo99 if respons_conf_women!=""
label values respons_conf_women_yn yesNo99


* Clean Q45 
destring Q45_1_1 Q45_1_2 Q45_1_3 Q45_1_4 Q45_2_1 Q45_2_2 Q45_2_3 Q45_2_4 Q45_3_1 Q45_3_2 Q45_3_3 Q45_3_4 Q45_4_1 Q45_4_2 Q45_4_3 Q45_4_4, gen(age_mngsenior_sa_m age_mngsenior_nonsa_m age_mngsenior_sa_f age_mngsenior_nonsa_f age_mngmid_sa_m age_mngmid_nonsa_m age_mngmid_sa_f age_mngmid_nonsa_f age_mngfirst_sa_m age_mngfirst_nonsa_m age_mngfirst_sa_f age_mngfirst_nonsa_f age_mngnone_sa_m age_mngnone_nonsa_m age_mngnone_sa_f age_mngnone_nonsa_f)
replace age_mngsenior_sa_m=. if age_mngsenior_sa_m==0
replace age_mngsenior_nonsa_m=. if age_mngsenior_nonsa_m==0
replace age_mngsenior_sa_f=. if age_mngsenior_sa_f==0
replace age_mngsenior_nonsa_f=. if age_mngsenior_nonsa_f==0
replace age_mngmid_sa_m=. if age_mngmid_sa_m==0
replace age_mngmid_nonsa_m=. if age_mngmid_nonsa_m==0
replace age_mngmid_sa_f=. if age_mngmid_sa_f==0
replace age_mngmid_nonsa_f=. if age_mngmid_nonsa_f==0
replace age_mngfirst_sa_m=. if age_mngfirst_sa_m==0
replace age_mngfirst_nonsa_m=. if age_mngfirst_nonsa_m==0
replace age_mngfirst_sa_f=. if age_mngfirst_sa_f==0
replace age_mngfirst_nonsa_f=. if age_mngfirst_nonsa_f==0
replace age_mngnone_sa_m=. if age_mngnone_sa_m==0
replace age_mngnone_nonsa_m=. if age_mngnone_nonsa_m==0
replace age_mngnone_sa_f=. if age_mngnone_sa_f==0
replace age_mngnone_nonsa_f=. if age_mngnone_nonsa_f==0

label variable age_mngsenior_sa_m "Average age of Senior Management Saudi Men"
label variable age_mngsenior_nonsa_m "Average age of Senior Management Non-Saudi Men"
label variable age_mngsenior_sa_f "Average age of Senior Management Saudi Women"
label variable age_mngsenior_nonsa_f "Average age of Senior Management Non-Saudi Women"
label variable age_mngmid_sa_m "Average age of Middle-Management Saudi Men"
label variable age_mngmid_nonsa_m "Average age of Middle-Management Non-Saudi Men"
label variable age_mngmid_sa_f "Average age of Middle-Management Saudi Women"
label variable age_mngmid_nonsa_f "Average age of Middle-Management Non-Saudi Women"
label variable age_mngfirst_sa_m "Average age of First-level Management Saudi Men"
label variable age_mngfirst_nonsa_m "Average age of First-level Management Non-Saudi Men"
label variable age_mngfirst_sa_f "Average age of First-level Management Saudi Women"
label variable age_mngfirst_nonsa_f "Average age of First-level Management Non-Saudi Women"
label variable age_mngnone_sa_m "Average age of Non-management Saudi Men"
label variable age_mngnone_nonsa_m "Average age of Non-management Non-Saudi Men"
label variable age_mngnone_sa_f "Average age of Non-management Saudi Women"
label variable age_mngnone_nonsa_f "Average age of Non-management Non-Saudi Women"


* Clean Q46
destring Q46_*, gen(promsnr_sa_m promsnr_nonsa_m promsnr_sa_f promsnr_nonsa_f prommid_sa_m prommid_nonsa_m prommid_sa_f prommid_nonsa_f promfirst_sa_m promfirst_nonsa_m promfirst_sa_f promfirst_nonsa_f promnonmng_sa_m promnonmng_nonsa_m promnonmng_sa_f promnonmng_nonsa_f)
label variable promsnr_sa_m "Q46 Number of Saudi men promoted to senior management" 
label variable promsnr_nonsa_m "Q46 Number of non-Saudi men promoted to senior management" 
label variable promsnr_sa_f "Q46 Number of Saudi women  promoted to senior management" 
label variable promsnr_nonsa_f "Q46 Number of non-Saudi women promoted to senior management" 
label variable prommid_sa_m "Q46 Number of Saudi men promoted to middle management" 
label variable prommid_nonsa_m "Q46 Number of non-Saudi men promoted to middle management" 
label variable prommid_sa_f "Q46 Number of Saudi women promoted to middle management" 
label variable prommid_nonsa_f "Q46 Number of non-Saudi women promoted to middle management" 
label variable promfirst_sa_m "Q46 Number of Saudi men promoted to first level management" 
label variable promfirst_nonsa_m "Q46 Number of non-Saudi men promoted to first level management" 
label variable promfirst_sa_f "Q46 Number of Saudi women promoted to first level management" 
label variable promfirst_nonsa_f "Q46 Number of non-Saudi women promoted to first level management" 
label variable promnonmng_sa_m "Number of Saudi men promoted from one level to another in non-management positions" 
label variable promnonmng_nonsa_m "Number of non-Saudi men promoted from one level to another in non-management positions" 
label variable promnonmng_sa_f "Number of Saudi women promoted from one level to another in non-management positions" 
label variable promnonmng_nonsa_f "Number of non-Saudi women promoted from one level to another in non-management positions" 

* Clean Q47
destring Q47_*, gen(promyr_senior_sa_m promyr_senior_nonsa_m promyr_senior_sa_f promyr_senior_nonsa_f promyr_mid_sa_m promyr_mid_nonsa_m promyr_mid_sa_f promyr_mid_nonsa_f promyr_first_sa_m promyr_first_nonsa_m promyr_first_sa_f promyr_first_nonsa_f promyr_none_sa_m promyr_none_nonsa_m promyr_none_sa_f promyr_none_nonsa_f)
foreach var of varlist promyr_* {
	replace `var'=. if `var'==0
}

* Clean Q48
replace Q48_1="Internal recruitment " if Q48_98_TEXT=="Promote from within "
replace Q48_98="" if Q48_98_TEXT=="Promote from within "
replace Q48_98_TEXT="" if Q48_98_TEXT=="Promote from within "

renvars Q48_1-Q48_99 \ mnghireinternal mnghirehunters mnghireweb mnghireonline mnghirelabgateway mnghirenewspaper mnghireflyers mnghireword mnghiresocial mnghireother mnghirenoanswer


* Clean Q49: 32 companies didn't answer this question
replace Q49_1="Men and women have the same opportunities for promotion and professional development in this organization" if Q49_98_TEXT=="الحمد لله لا توجد معوقات"
replace Q49_98="" if Q49_98_TEXT=="الحمد لله لا توجد معوقات"
replace Q49_98_TEXT="" if Q49_98_TEXT=="الحمد لله لا توجد معوقات"

replace Q49_1="Men and women have the same opportunities for promotion and professional development in this organization" if Q49_98_TEXT=="لا يوجد "
replace Q49_98="" if Q49_98_TEXT=="لا يوجد "
replace Q49_98_TEXT="" if Q49_98_TEXT=="لا يوجد "

replace Q49_1="Men and women have the same opportunities for promotion and professional development in this organization" if Q49_98_TEXT=="لا يوجد معوقات"
replace Q49_98="" if Q49_98_TEXT=="لا يوجد معوقات"
replace Q49_98_TEXT="" if Q49_98_TEXT=="لا يوجد معوقات"

renvars Q49_1-Q49_99 \ nopromnone nopromtraining nopromnetwork nopromrespon  nopromlesslikely nopromhours noprommobility nopromedu nopromexper nopromdiscrim nopromfamilysupport nopromother nopromnoanswer


* Clean Q50
destring Q50_*, replace
rename Q50_1_1 rsgn_sa_m
rename Q50_1_2 rsgn_sa_f
rename Q50_2_1 rsgn_nonsa_m
rename Q50_2_2 rsgn_nonsa_f
label variable rsgn_sa_m "Q50 Number of resigned Saudi men" 
label variable rsgn_sa_f "Q50 Number of resigned Saudi women" 
label variable rsgn_nonsa_m "Q50 Number of resigned non-Saudi men" 
label variable rsgn_nonsa_f "Q50 Number of resigned non-Saudi women" 

* Clean Q51
replace Q51_4_TEXT="" if Q51_4_1==""&Q51_4_2==""
replace Q51_4_1="" if Q51_4_TEXT==""
replace Q51_4_2="" if Q51_4_TEXT==""

replace Q51_1_1="Male" if Q51_4_TEXT=="وظيفة حكومية " & Q51_4_1=="Male"
replace Q51_4_1="" if Q51_4_TEXT=="وظيفة حكومية "
replace Q51_4_TEXT="" if Q51_4_TEXT=="وظيفة حكومية "

renvars Q51_1_* \ turnover_offer_men turnover_offer_women
renvars Q51_2_* \ turnover_respons_men turnover_respons_women
renvars Q51_3_* \ turnover_health_men turnover_health_women
renvars Q51_4_* \ turnover_other_men turnover_other_women turnover_other_label

* Clean Q52
encode Q52, gen(paidmatleave) label(yesNo99)

* Clean Q53
destring Q53, gen(paidmatleavedays)

* Clean Q54
encode Q54, gen(paidpatleave) label(yesNo99)

* Clean Q55
destring Q55, gen(paidpatleavedays)

* Clean Q56

// recode "no support mechanism" responses in other.
replace Q56_8="No supporting mechanisms are offered" if Q56_98_TEXT=="لايوجد"
replace Q56_98_TEXT = "" if Q56_8!=""

// drop other answers that can't be recoded if a valid choice was made
egen choice = concat(Q56_1-Q56_8)
assert choice!="" if strpos(Q56_98_TEXT,"هدايا داخلية") 
replace Q56_98_TEXT = "" if strpos(Q56_98_TEXT,"هدايا داخلية") 
assert choice!="" if strpos(Q56_98_TEXT,"عمل عن بعد اضافي")
replace Q56_98_TEXT = "" if strpos(Q56_98_TEXT,"عمل عن بعد اضافي")
drop choice

renvars Q56_1-Q56_99 \ famsup_subsid famsup_onsitedaycare famsup_breastfe famsup_internal famsup_infopack famsup_coach famsup_workshop famsup_none famsup_other famsup_noanswer

egen temp = concat(famsup_subsid famsup_onsitedaycare famsup_breastfe famsup_internal famsup_infopack famsup_coach famsup_workshop famsup_other)

gen famsup_subsid_yn = "No":yesNo99 if temp!=""
replace famsup_subsid_yn = . if famsup_none!=""
replace famsup_subsid_yn = "Yes":yesNo99 if famsup_subsid!=""
label values famsup_subsid_yn yesNo99

gen famsup_onsitedaycare_yn = "No":yesNo99 if temp!=""
replace famsup_onsitedaycare_yn = . if famsup_none!=""
replace famsup_onsitedaycare_yn = "Yes":yesNo99 if famsup_onsitedaycare!=""
label values famsup_onsitedaycare_yn yesNo99

gen famsup_breastfe_yn = "No":yesNo99 if temp!=""
replace famsup_breastfe_yn = . if famsup_none!=""
replace famsup_breastfe_yn = "Yes":yesNo99 if famsup_breastfe!=""
label values famsup_breastfe_yn yesNo99

gen famsup_internal_yn = "No":yesNo99 if temp!=""
replace famsup_internal_yn = . if famsup_none!=""
replace famsup_internal_yn = "Yes":yesNo99 if famsup_internal!=""
label values famsup_internal_yn yesNo99

gen famsup_infopack_yn = "No":yesNo99 if temp!=""
replace famsup_infopack_yn = . if famsup_none!=""
replace famsup_infopack_yn = "Yes":yesNo99 if famsup_infopack!=""
label values famsup_infopack_yn yesNo99

gen famsup_coach_yn = "No":yesNo99 if temp!=""
replace famsup_coach_yn = . if famsup_none!=""
replace famsup_coach_yn = "Yes":yesNo99 if famsup_coach!=""
label values famsup_coach_yn yesNo99

gen famsup_workshop_yn = "No":yesNo99 if temp!=""
replace famsup_workshop_yn = . if famsup_none!=""
replace famsup_workshop_yn = "Yes":yesNo99 if famsup_workshop!=""
label values famsup_workshop_yn yesNo99
drop temp 


egen temp = concat(famsup_subsid famsup_onsitedaycare famsup_breastfe famsup_internal famsup_infopack famsup_coach famsup_workshop famsup_other)
gen famsup = "No":yesNo99 if famsup_none!=""
replace famsup = "Yes":yesNo99 if temp!=""
replace famsup = 99 if famsup_noanswer!=""
label values famsup yesNo99
label variable famsup "Offer any support mechanisms, other than leave, for employees with family or caring responsibilities"
drop temp 

* Clean Q57
assert Q57_99==""
renvars Q57_1-Q57_99 \ balanceflexible balanceworkhome balancetelework balancepartime balancecompresweek balancesharpost balancetoil balanceunpaidleave balancenoanswer

egen temp = concat(balanceflexible balanceworkhome balancetelework balancepartime balancecompresweek balancesharpost balancetoil balanceunpaidleave balancenoanswer)
gen balanceflexible_yn = "No":yesNo99 if temp!=""
replace balanceflexible_yn = "Yes":yesNo99 if balanceflexible!=""
replace balanceflexible_yn = . if balancenoanswer!=""
label values balanceflexible_yn yesNo99

gen balanceworkhome_yn = "No":yesNo99 if temp!=""
replace balanceworkhome_yn = "Yes":yesNo99 if balanceworkhome!=""
replace balanceworkhome_yn = . if balancenoanswer!=""
label values balanceworkhome_yn yesNo99

gen balancetelework_yn = "No":yesNo99 if temp!=""
replace balancetelework_yn = "Yes":yesNo99 if balancetelework!=""
replace balancetelework_yn = . if balancenoanswer!=""
label values balancetelework_yn yesNo99

gen balancepartime_yn = "No":yesNo99 if temp!=""
replace balancepartime_yn = "Yes":yesNo99 if balancepartime!=""
replace balancepartime_yn = . if balancenoanswer!=""
label values balancepartime_yn yesNo99

gen balancecompresweek_yn = "No":yesNo99 if temp!=""
replace balancecompresweek_yn = "Yes":yesNo99 if balancecompresweek!=""
replace balancecompresweek_yn = . if balancenoanswer!=""
label values balancecompresweek_yn yesNo99

gen balancesharpost_yn = "No":yesNo99 if temp!=""
replace balancesharpost_yn = "Yes":yesNo99 if balancesharpost!=""
replace balancesharpost_yn = . if balancenoanswer!=""
label values balancesharpost_yn yesNo99

gen balancetoil_yn = "No":yesNo99 if temp!=""
replace balancetoil_yn = "Yes":yesNo99 if balancetoil!=""
replace balancetoil_yn = . if balancenoanswer!=""
label values balancetoil_yn yesNo99

gen balanceunpaidleave_yn = "No":yesNo99 if temp!=""
replace balanceunpaidleave_yn = "Yes":yesNo99 if balanceunpaidleave!=""
replace balanceunpaidleave_yn = . if balancenoanswer!=""
label values balanceunpaidleave_yn yesNo99
drop temp



// needs correction based on discusion last week
// replace verified_family="Verified":verified_policy if balanceflexible!="" | balanceworkhome!="" 
// replace verified_family="Verified":verified_policy if paidpatleavemen=="Yes":yesNo99 | paidmatleave=="Yes":yesNo99
// replace verified_flexibleWork="Verified":verified_policy if balanceflexible!="" | balanceworkhome!="" 

* Clean Q58
label define growth ///
1 "(-) 21% or more" ///
2 "(-) 16% to 20%" ///
3 "(-) 11% to 15%" ///
4 "(-) 6% to 10%" ///
5 "(-) 1% to 5%" ///
6 "0%" ///
7 "(+) 1% to 5%" ///
8 "(+) 6% to 10%" ///
9 "(+) 11% to 15%" ///
10 "(+) 16% to 20%" ///
11 "(+) 21% or more" ///
99 "I prefer not to answer this question" 
encode Q58_1, gen(growthsales) label(growth)
encode Q58_2, gen(growthprofits) label(growth)

// TODO: cleaning of variables Q59 - Q62_98_TEXT
* Clean Q61
replace Q61="90% of my workforce has already returned to their usual workplace" if Q61_98_TEXT=="لم يتاثر العاملين خلال الجائحة "
replace Q61="90% of my workforce has already returned to their usual workplace" if Q61_98_TEXT=="third quarter of 2020"
replace Q61_98_TEXT="" if Q61_98_TEXT=="لم يتاثر العاملين خلال الجائحة "
replace Q61_98_TEXT="" if Q61_98_TEXT=="third quarter of 2020"
encode Q61, gen(return90)

* Clean Q63
destring Q63_*, replace
rename Q63_1_1 term_sa_m
rename Q63_1_2 term_sa_f
rename Q63_2_1 term_nonsa_m
rename Q63_2_2 term_nonsa_f
label variable term_sa_m "Q63 Number of terminated Saudi men" 
label variable term_sa_f "Q63 Number of terminated Saudi women" 
label variable term_nonsa_m "Q63 Number of terminated non-Saudi men" 
label variable term_nonsa_f "Q63 Number of terminated non-Saudi women" 

// TODO: cleaning of variables Q64 - Q77

* Clean Q70
replace Q70_4="Contacted and reassured employees personally of any uncertainty " if Q70_98_TEXT=="مشاركة استبيان للموظفين لمعرفة مخاوفهم وطمأنتهم ووجود تواصل بشكل مباشر مع الإدارة"
replace Q70_98="" if Q70_98_TEXT=="مشاركة استبيان للموظفين لمعرفة مخاوفهم وطمأنتهم ووجود تواصل بشكل مباشر مع الإدارة"
replace Q70_98_TEXT="" if Q70_98_TEXT=="مشاركة استبيان للموظفين لمعرفة مخاوفهم وطمأنتهم ووجود تواصل بشكل مباشر مع الإدارة"
replace Q70_3="Raised awareness for Covid-19 precautionary measures and standards of care " if Q70_98_TEXT=="منشورات توعوية لكيفية التعامل مع الجائحة و الاجراءات الاحترازية "
replace Q70_98="" if Q70_98_TEXT=="منشورات توعوية لكيفية التعامل مع الجائحة و الاجراءات الاحترازية "
replace Q70_98_TEXT="" if Q70_98_TEXT=="منشورات توعوية لكيفية التعامل مع الجائحة و الاجراءات الاحترازية "

renvars Q70_1-Q70_99 \ uncertainmeetings uncertainhotline unucertainawareness uncertaincontact uncertainother uncertainnoanswer

* Clean Q71
replace Q71_2="Move some or all business activities online " if Q71_98_TEXT=="العمل عن بعد عند الحاجة"
replace Q71_98="" if Q71_98_TEXT=="العمل عن بعد عند الحاجة"
replace Q71_98_TEXT="" if Q71_98_TEXT=="العمل عن بعد عند الحاجة"
renvars Q71_1-Q71_99 \ businessproximity businessonline businessdelivery businessnewtech businessworkspace businessother businessnoanswer

* Clean Q72
replace Q72_1="Continue to increase size of employees" if Q72_98_TEXT=="التوظيف مستمر "
replace Q72_1="Continue to increase size of employees" if Q72_98_TEXT=="increase and implement more social distancing"
replace Q72_3="Allow remote work contracts " if Q72_98_TEXT=="وجود العمل عن بعد" 
replace Q72_98="" if Q72_98_TEXT=="التوظيف مستمر "
replace Q72_98="" if Q72_98_TEXT=="increase and implement more social distancing"
replace Q72_98="" if Q72_98_TEXT=="وجود العمل عن بعد"
replace Q72_98_TEXT="" if Q72_98_TEXT=="التوظيف مستمر "
replace Q72_98_TEXT="" if Q72_98_TEXT=="increase and implement more social distancing"
replace Q72_98_TEXT="" if Q72_98_TEXT=="وجود العمل عن بعد"

renvars Q72_1-Q72_99 \ empmodelincrease empmodelreduce empmodelremote empmodelparttime empmodelfreelance empmodelhours empmodelother empmodelnoanswer


* Clean Q73
renvars Q73_1-Q73_99 \ remotebartrandition remotebarunder remotebartech remotebardata remotebarother remotebarnoanswer 

* Clean Q74
encode Q74, gen(paydeduct)

* Clean Q75 
renvars Q75_1-Q75_99 \ techvirtualgov techcyber techautomation techsupplychain techother technoanswer

gen shr_full_sa_f = full_sa_f/(full_sa_f + full_sa_m) 
label define actual_rep ///
1 "Men are under-represented in this organization " ///
2 "Men and women are equally represented in this organization " ///
3 "Women are under-represented in this organization " 
gen actual_rep = 1 if (shr_full_sa_f>0.7)
replace actual_rep = 2 if (shr_full_sa_f<=0.7 & shr_full_sa_f>=0.3)
replace actual_rep = 3 if (shr_full_sa_f<0.3)
replace actual_rep = . if shr_full_sa_f==.
label values actual_rep actual_rep

* (12) Drop unused variables
// drop Status IPAddress RecordedDate RecipientLastName RecipientFirstName RecipientEmail ExternalReference DistributionChannel UserLanguage Consent EndDate PartnerofAlnahda ScorecardRequested StartDate Progress Durationinseconds Finished Q1 Q2_* Q3 Q4 comtype_ Q5_1-BE Q6_* Q7 Q8 Q9 Q10 Q11 Q12_*  verified_*_ Q21 - Q28_98_TEXT Q29_1 - Q30 Q33_1 - Q35_8_99 Q37_1_1 - Q42_2_TEXT Q44_1_1 - Q45_4_4 Q47_1_1 - Q49_98_TEXT Q51_1_1 - Q62_98_TEXT Q64 - Q77

drop if startdate_AST==.
sort startdate_AST
save "$hr_dta/scorecard_data.dta", replace


********************************************************************************
* SECTION 5: SCORECARD ANALYSIS
********************************************************************************

use "$hr_dta/scorecard_data.dta", clear

* (1) PARTICIPATION

* (1.1) Share of females in the organization (Saudi/Non-Saudi/Total)
gen f = sa_f + nonsa_f
gen m = sa_m + nonsa_m

gen shr_sa_f = sa_f/(sa_f + sa_m) * 100
gen shr_nonsa_f = nonsa_f/(nonsa_f + nonsa_m) * 100
gen shr_f = (f)/(f + m) * 100
tabstat shr_sa_f shr_nonsa_f shr_f, by(industry) s(mean)

gen partGap_sa = shr_sa_f/(100-shr_sa_f) * 100
gen partGap_nonsa = shr_nonsa_f/(100-shr_nonsa_f) * 100
gen partGap = shr_f/(100-shr_f) * 100
tabstat partGap_sa partGap_nonsa partGap, by(industry) s(mean)

* (1.2) Share of females in the organization in full-time positions (Saudi/Non-Saudi/Total)
gen shr_full_sa_f = full_sa_f/(full_sa_f + full_sa_m) * 100
gen shr_full_nonsa_f = full_nonsa_f/(full_nonsa_f + full_nonsa_m) * 100
gen shr_full_f = (full_sa_f + full_nonsa_f)/(full_sa_f + full_nonsa_f + full_sa_m + full_nonsa_m) * 100
tabstat shr_full_sa_f shr_full_nonsa_f shr_full_f, by(industry) s(mean)

gen partGap_full_sa = shr_full_sa_f/(100-shr_full_sa_f) * 100
gen partGap_full_nonsa = shr_full_nonsa_f/(100-shr_full_nonsa_f) * 100
gen partGap_full = shr_full_f/(100-shr_full_f) * 100
tabstat partGap_full_sa partGap_full_nonsa partGap_full, by(industry) s(mean)


* (2) CAREER DEVELOPMENT
* (2.1) Share of females in managerial positions (Saudi/Non-Saudi/Total) 
// @Team: some companies have missing numbers of managers.
gen mng_sa_m = mngbrd_sa_m + mngexc_sa_m + mngmid_sa_m + mngfirst_sa_m
gen mng_sa_f = mngbrd_sa_f + mngexc_sa_f + mngmid_sa_f + mngfirst_sa_f
gen mng_nonsa_m = mngbrd_nonsa_m + mngexc_nonsa_m + mngmid_nonsa_m + mngfirst_nonsa_m
gen mng_nonsa_f = mngbrd_nonsa_f + mngexc_nonsa_f + mngmid_nonsa_f + mngfirst_nonsa_f
gen mng_m = mng_sa_m + mng_nonsa_m
gen mng_f = mng_sa_f + mng_nonsa_f
gen shr_mng_sa_f = mng_sa_f/(mng_sa_f + mng_sa_m) * 100
gen shr_mng_nonsa_f = mng_nonsa_f/(mng_nonsa_f + mng_nonsa_m) * 100
gen shr_mng_f = mng_f/(mng_f + mng_m) * 100
tabstat shr_mng_sa_f shr_mng_nonsa_f shr_mng_f, by(industry) s(mean)

gen mangGap_sa = shr_mng_sa_f/(100-shr_mng_sa_f) * 100
gen mangGap_nonsa = shr_mng_nonsa_f/(100-shr_mng_nonsa_f) * 100
gen mangGap = shr_mng_f/(100-shr_mng_f) * 100
tabstat mangGap_sa mangGap_nonsa mangGap, by(industry) s(mean)

* (2.2) Gender gap in promotions to/within managerial positions (Saudi/Non-Saudi/Total) 
gen prommng_sa_m = promsnr_sa_m + prommid_sa_m + promfirst_sa_m
gen prommng_sa_f = promsnr_sa_f + prommid_sa_f + promfirst_sa_f
gen prommng_nonsa_m = promsnr_nonsa_m + prommid_nonsa_m + promfirst_nonsa_m
gen prommng_nonsa_f = promsnr_nonsa_f + prommid_nonsa_f + promfirst_nonsa_f
gen prommng_m = prommng_sa_m + prommng_nonsa_m
gen prommng_f = prommng_sa_f + prommng_nonsa_f

gen shr_prommng_sa = prommng_sa_f/(prommng_sa_f+prommng_sa_m) * 100
gen shr_prommng_nonsa = prommng_nonsa_f/(prommng_nonsa_f+prommng_nonsa_m) * 100
gen shr_prommng = prommng_f/(prommng_f+prommng_m) * 100

gen promgap_mng_sa = shr_prommng_sa/(100-shr_prommng_sa) * 100
gen promgap_mng_nonsa = shr_prommng_nonsa/(100-shr_prommng_nonsa) * 100
gen promgap_mng = shr_prommng/(100-shr_prommng) * 100
tabstat promgap_mng_sa promgap_mng_nonsa promgap_mng, by(industry) s(mean)

* (2.3) Gender gap in promotions within nonmanagerial positions (Saudi/Non-Saudi/Total)
gen promnonmng_m = promnonmng_sa_m + promnonmng_nonsa_m
gen promnonmng_f = promnonmng_sa_f + promnonmng_nonsa_f
gen shr_promnonmng_sa = promnonmng_sa_f/(promnonmng_sa_f+promnonmng_sa_m) * 100
gen shr_promnonmng_nonsa = promnonmng_nonsa_f/(promnonmng_nonsa_f+promnonmng_nonsa_m)* 100
gen shr_promnonmng = promnonmng_f/(promnonmng_f+promnonmng_m) * 100
tabstat shr_promnonmng_sa shr_promnonmng_nonsa shr_promnonmng, by(industry) s(mean)

gen promgap_nonmng_sa = shr_promnonmng_sa/(100-shr_promnonmng_sa) * 100
gen promgap_nonmng_nonsa = shr_promnonmng_nonsa/(100-shr_promnonmng_nonsa) * 100
gen promgap_nonmng = shr_promnonmng/(100-shr_promnonmng) * 100
tabstat promgap_nonmng_sa promgap_nonmng_nonsa promgap_nonmng, by(industry) s(mean)


* (3) COMPENSATION
// @Team: I need help with the formula for wage gap
gen wagegap_sa = 0
gen wagegap_nonsa = 0
gen wagegap = 0


* (4) CORPORATE POLICIES & SUPPORT MECHANISM
// We calculate the share of company that answered yes of total participating companies
// Should we remove those whose answer is 99 from the share?  
bysort industry: tab1 pol_recruitment 
bysort industry: tab1 pol_promotions 
bysort industry: tab1 pol_retention 
bysort industry: tab1 pol_training 
bysort industry: tab1 pol_payEquity 
bysort industry: tab1 pol_flexibleWork 
bysort industry: tab1 pol_family 
bysort industry: tab1 pol_sexHarass 

* (5) RESPONSE TO COVID-19
* (5.1) Share of females who resigned or were terminated in 2020 (Saudi/Non-Saudi/Total) 
// @Team: confirm these calculations + How to deal with missing values
gen rsgnterm_sa_m = rsgn_sa_m + term_sa_m
gen rsgnterm_sa_f = rsgn_sa_f + term_sa_f
gen rsgnterm_nonsa_m = rsgn_nonsa_m + term_nonsa_m
gen rsgnterm_nonsa_f = rsgn_nonsa_f + term_nonsa_f
gen rsgnterm_m = rsgnterm_sa_m + rsgnterm_nonsa_m
gen rsgnterm_f = rsgnterm_sa_f + rsgnterm_nonsa_f
gen shr_rsgnterm_sa = rsgnterm_sa_f/(rsgnterm_sa_f+rsgnterm_sa_m) * 100
gen shr_rsgnterm_nonsa = rsgnterm_nonsa_f/(rsgnterm_nonsa_f+rsgnterm_nonsa_m) * 100
gen shr_rsgnterm = rsgnterm_f/(rsgnterm_f+rsgnterm_m) * 100
tabstat  shr_rsgnterm_sa shr_rsgnterm_nonsa shr_rsgnterm, by(industry) s(mean)


* (6) SCORES
// egen part_score = rowmean(shr_sa_f shr_nonsa_f shr_f shr_full_sa_f shr_full_nonsa_f shr_full_f)

// egen career_score = rowmean(shr_sa_f shr_nonsa_f shr_f shr_full_sa_f shr_full_nonsa_f shr_full_f)


* (7) EXPORT DATA
keep company id comsize comtype industry shr_* promgap* wagegap* partGap* pol_* example_* verified_* scorecard

quietly foreach v in shr_sa_f shr_nonsa_f shr_f shr_full_sa_f shr_full_nonsa_f shr_full_f shr_mng_sa_f shr_mng_nonsa_f shr_mng_f promgap_mng_sa promgap_mng_nonsa promgap_mng promgap_nonmng_sa promgap_nonmng_nonsa promgap_nonmng wagegap_sa wagegap_nonsa wagegap shr_rsgnterm_sa shr_rsgnterm_nonsa shr_rsgnterm partGap_sa partGap_nonsa partGap partGap_full_sa partGap_full_nonsa partGap_full shr_prommng_sa shr_prommng_nonsa shr_prommng{
	bysort industry: egen avg`v' = mean(`v')
}

quietly foreach v in pol_recruitment pol_promotions pol_retention pol_training pol_payEquity pol_flexibleWork pol_family pol_sexHarass {
	gen `v'_ = (`v'==1) // this counts both NAs and No as 0s
	bysort industry: egen avg`v' = mean(`v'_ ) 
	replace avg`v' = avg`v' * 100
	drop `v'_
}

sort company
export excel using "$hr_dta/scorecard_result.xlsx", firstrow(variables) replace


********************************************************************************
* SECTION 6: DE-IDENTIFY EMPLOYEE DATA
********************************************************************************

use "$emp_dta/emp_data.dta", replace

sort company
egen companyid = group(company)
drop company surveyname
drop *date* progress duration finished filling_method rep gender industry industry_emp
order companyid 
browse
save "$emp_dta/emp_data_deid.dta", replace
